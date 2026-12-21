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
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * REC-05 migration proof on an isolated schema (same pattern as
 * ItemVersionConfigAuthorityMigrationTest): migrate to V200, seed multi-point
 * and single-point item versions, migrate to latest and assert V201 added the
 * labels column and backfilled only multi-point rows with the served default.
 */
class MultiPointLabelsMigrationTest {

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
                "MultiPointLabelsMigrationTest disabled: no Docker (hermetic container) "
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

    private static void seedVersions(Connection conn) throws Exception {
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
        insertVersion(conn, "ver-multi", 1, true);
        insertVersion(conn, "ver-single", 2, false);
        insertVersion(conn, "ver-multi-2", 3, true);
    }

    private static void insertVersion(Connection conn, String id, int versionNo,
                                      boolean multiPoint) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("""
                INSERT INTO platform_item_versions
                    (id, item_id, version_no, status, label, instruction, multi_point,
                     created_at, updated_at)
                VALUES (?, 'item-1', ?, 'DRAFT', 'Label', 'Instruction', ?, NOW(6), NOW(6))
                """)) {
            ps.setString(1, id);
            ps.setInt(2, versionNo);
            ps.setBoolean(3, multiPoint);
            ps.executeUpdate();
        }
    }

    private static String labels(Connection conn, String id) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT multi_point_labels_json FROM platform_item_versions WHERE id = ?")) {
            ps.setString(1, id);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getString(1);
            }
        }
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

    @Test
    void v201AddsLabelsAndBackfillsOnlyMultiPointVersions() throws Exception {
        isolated(url -> {
            flyway(url, "200").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                seedVersions(conn);
                assertEquals(0, columnCount(conn, "multi_point_labels_json"),
                        "the column does not exist before V201");
            }
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                assertEquals(1, columnCount(conn, "multi_point_labels_json"));
                assertEquals("[\"FL\",\"FR\",\"RL\",\"RR\"]", labels(conn, "ver-multi"));
                assertEquals("[\"FL\",\"FR\",\"RL\",\"RR\"]", labels(conn, "ver-multi-2"));
                assertNull(labels(conn, "ver-single"),
                        "single-point versions keep the null payload");
                // An explicitly configured list is never rewritten.
                try (PreparedStatement ps = conn.prepareStatement("""
                        UPDATE platform_item_versions SET multi_point_labels_json = ?
                        WHERE id = 'ver-multi'
                        """)) {
                    ps.setString(1, "[\"LEFT\",\"RIGHT\"]");
                    ps.executeUpdate();
                }
                assertEquals("[\"LEFT\",\"RIGHT\"]", labels(conn, "ver-multi"));
            }
        });
    }
}
