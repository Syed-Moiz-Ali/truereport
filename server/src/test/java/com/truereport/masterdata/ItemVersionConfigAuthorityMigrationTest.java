package com.truereport.masterdata;

import com.truereport.support.HermeticMysql;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * C2-01/C7-01 migration proof on an isolated schema (same pattern as
 * PlatformTaxonomyMigrationTest): migrate to V190, seed item versions with JSON
 * config payloads (ordered, duplicate, empty, invalid and NULL), migrate to V194
 * and assert the platform_item_version_* tables mirror every JSON entry
 * row-for-row; then migrate to latest and assert V195 dropped only the mirrored
 * columns, kept severity/applicability, preserved every relational row and
 * rescued JSON-only residue before the drop.
 */
class ItemVersionConfigAuthorityMigrationTest {

    private String server;
    private String user;
    private String password;

    @BeforeEach
    void resolveConnection() {
        var container = HermeticMysql.container();
        if (container.isPresent()) {
            server = HermeticMysql.rootJdbcUrl(container.get());
            user = container.get().getUsername();
            password = container.get().getPassword();
            return;
        }
        String envPassword = System.getenv("MIGRATION_TEST_PASSWORD");
        Assumptions.assumeTrue(envPassword != null && !envPassword.isBlank(),
                "ItemVersionConfigAuthorityMigrationTest disabled: no Docker (hermetic container) "
                        + "and no MIGRATION_TEST_PASSWORD env");
        server = System.getenv()
                .getOrDefault("MIGRATION_TEST_SERVER_URL", "jdbc:mysql://localhost:3306/");
        user = System.getenv().getOrDefault("MIGRATION_TEST_USER", "root");
        password = envPassword;
    }

    interface Check {
        void run(String url) throws Exception;
    }

    void isolated(Check check) throws Exception {
        String schema = "truereport_qa_migration_" + UUID.randomUUID().toString().replace("-", "");
        boolean created = false;
        try (var connection = DriverManager.getConnection(server, user, password);
                var statement = connection.createStatement()) {
            statement.execute(
                    "CREATE DATABASE "
                            + schema
                            + " CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
            created = true;
            check.run(
                    server
                            + schema
                            + "?allowPublicKeyRetrieval=true&useSSL=false&serverTimezone=UTC");
        } finally {
            if (created) {
                if (!schema.matches("truereport_qa_migration_[a-f0-9]{32}")) {
                    throw new IllegalStateException("Unsafe test schema");
                }
                try (var connection = DriverManager.getConnection(server, user, password);
                        var statement = connection.createStatement()) {
                    statement.execute("DROP DATABASE " + schema);
                }
            }
        }
    }

    Flyway flyway(String url, String target) {
        var config =
                Flyway.configure()
                        .dataSource(url, user, password)
                        .locations("classpath:db/migration", "classpath:db/migration-mysql");
        if (target != null) config.target(MigrationVersion.fromVersion(target));
        return config.load();
    }

    private static void seedParentRows(Connection conn) throws Exception {
        try (var statement = conn.createStatement()) {
            statement.execute("""
                    INSERT INTO platform_categories
                        (id, code, name, status, sort_order, created_at, updated_at, version)
                    VALUES ('cat-1', 'CAT1', 'Category', 'ACTIVE', 1, NOW(6), NOW(6), 0)
                    """);
            statement.execute("""
                    INSERT INTO platform_items
                        (id, stable_code, category_id, status, sort_order,
                         created_at, updated_at, version)
                    VALUES ('item-1', 'ITEM1', 'cat-1', 'DRAFT', 1, NOW(6), NOW(6), 0)
                    """);
        }
    }

    private static void seedVersion(Connection conn, String id, int versionNo,
                                    String resultOptions, String reasonCodes,
                                    String equipmentIds, String severity,
                                    String applicability) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("""
                INSERT INTO platform_item_versions
                    (id, item_id, version_no, status, label, instruction, created_at, updated_at)
                VALUES (?, 'item-1', ?, 'DRAFT', 'Label', 'Instruction', NOW(6), NOW(6))
                """)) {
            ps.setString(1, id);
            ps.setInt(2, versionNo);
            ps.executeUpdate();
        }
        try (PreparedStatement ps = conn.prepareStatement("""
                UPDATE platform_item_versions
                SET result_options_json = ?, reason_codes_json = ?, equipment_ids_json = ?,
                    severity_policy_json = ?, applicability_json = ?
                WHERE id = ?
                """)) {
            ps.setString(1, resultOptions);
            ps.setString(2, reasonCodes);
            ps.setString(3, equipmentIds);
            ps.setString(4, severity);
            ps.setString(5, applicability);
            ps.setString(6, id);
            ps.executeUpdate();
        }
    }

    private static void seedStandardVersions(Connection conn) throws Exception {
        seedVersion(conn, "ver-1", 1,
                "[\"NO_ISSUE_OBSERVED\",\"ATTENTION_RECOMMENDED\",\"DEFECT_FOUND\"]",
                "[\"R_A\",\"R_B\"]",
                "[\"11111111-1111-1111-1111-111111111111\",\"22222222-2222-2222-2222-222222222222\"]",
                "{\"severity\":\"HIGH\"}", "{\"mileage\":true}");
        seedVersion(conn, "ver-dup", 2,
                "[\"DEFECT_FOUND\",\"DEFECT_FOUND\",\"NO_ISSUE_OBSERVED\"]",
                "[]", "[]", "{}", "{}");
        seedVersion(conn, "ver-invalid", 3,
                "not json", "{broken", "[]", "not json", "[]");
        seedVersion(conn, "ver-empty", 4, "[]", "[]", "[]", "{}", "{}");
        seedVersion(conn, "ver-null", 5, null, null, null, null, null);
    }

    private static List<String> codeOrder(Connection conn, String table, String column,
                                          String versionId) throws Exception {
        List<String> rows = new ArrayList<>();
        try (PreparedStatement ps = conn.prepareStatement("SELECT " + column
                + ", sort_order FROM " + table
                + " WHERE item_version_id = ? ORDER BY sort_order, " + column)) {
            ps.setString(1, versionId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    rows.add(rs.getString(1) + ":" + rs.getInt(2));
                }
            }
        }
        return rows;
    }

    private static List<String> listPayload(Connection conn, String versionId) throws Exception {
        List<String> rows = new ArrayList<>();
        for (String[] source : new String[][]{
                {"platform_item_version_result_options", "result_code"},
                {"platform_item_version_reason_codes", "reason_code"},
                {"platform_item_version_equipment", "equipment_id"}}) {
            rows.add(source[0] + "=" + codeOrder(conn, source[0], source[1], versionId));
        }
        return rows;
    }

    private static List<String> column(Connection conn, String sql, String id) throws Exception {
        List<String> values = new ArrayList<>();
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, id);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    values.add(rs.getString(1));
                }
            }
        }
        return values;
    }

    private static int columnCount(Connection conn, String column) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("""
                SELECT COUNT(*) FROM information_schema.COLUMNS
                WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'platform_item_versions'
                  AND COLUMN_NAME = ?
                """)) {
            ps.setString(1, column);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getInt(1);
            }
        }
    }

    private static void assertMirrors(Connection conn, String versionId) throws Exception {
        assertEquals(List.of("NO_ISSUE_OBSERVED:0", "ATTENTION_RECOMMENDED:1",
                        "DEFECT_FOUND:2"),
                codeOrder(conn, "platform_item_version_result_options", "result_code",
                        versionId));
        assertEquals(List.of("R_A:0", "R_B:1"),
                codeOrder(conn, "platform_item_version_reason_codes", "reason_code",
                        versionId));
        assertEquals(List.of(
                        "11111111-1111-1111-1111-111111111111:0",
                        "22222222-2222-2222-2222-222222222222:1"),
                codeOrder(conn, "platform_item_version_equipment", "equipment_id",
                        versionId));
    }

    @Test
    void v191MirrorsJsonListsRowForRowAndKeepsJsonColumnsUntilC7() throws Exception {
        isolated(url -> {
            flyway(url, "190").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                seedParentRows(conn);
                seedStandardVersions(conn);
            }
            flyway(url, "194").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                // Row-for-row parity with the JSON arrays, order preserved.
                assertMirrors(conn, "ver-1");
                // Duplicates collapse on the primary key, first position kept.
                assertEquals(List.of("DEFECT_FOUND:0", "NO_ISSUE_OBSERVED:2"),
                        codeOrder(conn, "platform_item_version_result_options", "result_code",
                                "ver-dup"));
                // Invalid, empty and NULL payloads contribute nothing and never fail.
                for (String id : List.of("ver-invalid", "ver-empty", "ver-null")) {
                    assertEquals(List.of(), codeOrder(conn,
                            "platform_item_version_result_options", "result_code", id));
                    assertEquals(List.of(), codeOrder(conn,
                            "platform_item_version_reason_codes", "reason_code", id));
                    assertEquals(List.of(), codeOrder(conn,
                            "platform_item_version_equipment", "equipment_id", id));
                }
                // JSON columns are still present in the dual-read window (until V195).
                assertEquals(1, columnCount(conn, "result_options_json"));
                assertEquals(1, columnCount(conn, "reason_codes_json"));
                assertEquals(1, columnCount(conn, "equipment_ids_json"));
                assertEquals(List.of(
                                "[\"NO_ISSUE_OBSERVED\",\"ATTENTION_RECOMMENDED\",\"DEFECT_FOUND\"]"
                                        + "|{\"severity\":\"HIGH\"}|{\"mileage\":true}"),
                        column(conn, """
                                SELECT CONCAT(result_options_json, '|', severity_policy_json,
                                              '|', applicability_json)
                                FROM platform_item_versions WHERE id = ?
                                """, "ver-1"));
            }
        });
    }

    @Test
    void v195ServesIdenticalRelationalRowsAndKeepsSurvivors() throws Exception {
        isolated(url -> {
            flyway(url, "190").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                seedParentRows(conn);
                seedStandardVersions(conn);
            }
            flyway(url, "194").migrate();
            List<String> before;
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                before = listPayload(conn, "ver-1");
                // A writer that missed dual-write after V191: JSON-only residue.
                try (PreparedStatement ps = conn.prepareStatement("""
                        UPDATE platform_item_versions
                        SET result_options_json = '["RESIDUE_A","RESIDUE_B"]'
                        WHERE id = 'ver-dup'
                        """)) {
                    ps.executeUpdate();
                }
            }
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                // The pre-drop fixture serves byte-identical relational rows.
                assertEquals(before, listPayload(conn, "ver-1"));
                assertMirrors(conn, "ver-1");
                // JSON-only residue was mirrored, never silently dropped.
                assertEquals(List.of("DEFECT_FOUND:0", "RESIDUE_A:0", "RESIDUE_B:1",
                                "NO_ISSUE_OBSERVED:2"),
                        codeOrder(conn, "platform_item_version_result_options", "result_code",
                                "ver-dup"));
                // Mirrored columns are gone; the Q120 survivors stay with their values.
                for (String dropped : List.of("result_options_json", "reason_codes_json",
                        "equipment_ids_json")) {
                    assertEquals(0, columnCount(conn, dropped), dropped + " must be dropped");
                }
                assertEquals(1, columnCount(conn, "severity_policy_json"));
                assertEquals(1, columnCount(conn, "applicability_json"));
                assertEquals(List.of("{\"severity\":\"HIGH\"}|{\"mileage\":true}"),
                        column(conn, """
                                SELECT CONCAT(severity_policy_json, '|', applicability_json)
                                FROM platform_item_versions WHERE id = ?
                                """, "ver-1"));
            }
        });
    }
}
