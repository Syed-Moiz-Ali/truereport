package com.truereport.masterdata;

import com.truereport.shared.taxonomy.FieldRole;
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
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * C4-01 V192 proof (isolated schema, same pattern as PlatformTaxonomyMigrationTest):
 * migrate to V191, seed issue fields for every legacy code, a case/space variant
 * and unknown codes, then migrate to latest and assert the backfill equals
 * {@link FieldRole#legacyCodeMapping()} row-for-row - the SQL and Java mapping
 * cannot drift. Unknown codes stay NULL and the column stays nullable.
 */
class FieldRoleBackfillMigrationTest {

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
                "FieldRoleBackfillMigrationTest disabled: no Docker (hermetic container) "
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

    private static void seedParents(Connection conn) throws Exception {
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

    private static void seedVersion(Connection conn, String versionId, int versionNo)
            throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("""
                INSERT INTO platform_item_versions
                    (id, item_id, version_no, status, label, instruction, created_at, updated_at)
                VALUES (?, 'item-1', ?, 'DRAFT', 'Label', 'Instruction', NOW(6), NOW(6))
                """)) {
            ps.setString(1, versionId);
            ps.setInt(2, versionNo);
            ps.executeUpdate();
        }
    }

    private static void seedField(Connection conn, String id, String versionId,
                                  String fieldCode) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("""
                INSERT INTO platform_issue_fields
                    (id, item_version_id, field_code, label, input_type, is_required,
                     decimal_places, allow_multiple, allow_free_text, sort_order,
                     created_at, updated_at)
                VALUES (?, ?, ?, ?, 'SELECT', FALSE, 0, FALSE, FALSE, 0, NOW(6), NOW(6))
                """)) {
            ps.setString(1, id);
            ps.setString(2, versionId);
            ps.setString(3, fieldCode);
            ps.setString(4, fieldCode + " label");
            ps.executeUpdate();
        }
    }

    private static Map<String, String> roles(Connection conn, String versionId) throws Exception {
        Map<String, String> rows = new LinkedHashMap<>();
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT field_code, field_role FROM platform_issue_fields"
                        + " WHERE item_version_id = ? ORDER BY field_code")) {
            ps.setString(1, versionId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    rows.put(rs.getString(1), rs.getString(2));
                }
            }
        }
        return rows;
    }

    @Test
    void v192BackfillsTheLegacyMappingAndLeavesUnknownCodesNull() throws Exception {
        isolated(url -> {
            flyway(url, "191").migrate();
            Map<String, String> expected = new LinkedHashMap<>();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                seedParents(conn);
                seedVersion(conn, "ver-1", 1);
                seedVersion(conn, "ver-2", 2);
                int i = 0;
                for (Map.Entry<String, FieldRole> entry
                        : FieldRole.legacyCodeMapping().entrySet()) {
                    seedField(conn, "f-" + (++i), "ver-1", entry.getKey());
                    expected.put(entry.getKey(), entry.getValue().name());
                }
                seedField(conn, "f-unknown", "ver-1", "ODOMETER");
                seedField(conn, "f-custom", "ver-1", "CUSTOM_OBSERVATION");
                expected.put("ODOMETER", null);
                expected.put("CUSTOM_OBSERVATION", null);
                seedField(conn, "f-case", "ver-2", " location ");
                seedField(conn, "f-unknown2", "ver-2", "my_custom");
            }
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                assertEquals(expected, roles(conn, "ver-1"));
                // UPPER(code) mapping is case/whitespace tolerant like the Java fallback.
                Map<String, String> variant = new LinkedHashMap<>();
                variant.put(" location ", "LOCATION");
                variant.put("my_custom", null);
                assertEquals(variant, roles(conn, "ver-2"));
                // Nullable expand: a new field may be saved without a role.
                seedField(conn, "f-nullable", "ver-2", "BRAND_NEW");
                assertNull(roles(conn, "ver-2").get("BRAND_NEW"));
            }
        });
    }
}
