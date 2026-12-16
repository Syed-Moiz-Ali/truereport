package com.truereport.masterdata;

import com.truereport.support.HermeticMysql;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.nio.ByteBuffer;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.time.LocalDateTime;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * M2-03 V167 proof (isolated schema, same pattern as PlatformRoleMigrationTest):
 * migrate to V166, seed the legacy taxonomy tables, then migrate to latest and
 * assert the platform_* backfill copies every column exactly while the legacy
 * rows stay untouched.
 */
class PlatformTaxonomyMigrationTest {

    private static final LocalDateTime CREATED = LocalDateTime.of(2026, 12, 1, 10, 0, 0, 123456000);
    private static final LocalDateTime UPDATED = LocalDateTime.of(2026, 12, 2, 11, 30, 0, 654321000);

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
                "PlatformTaxonomyMigrationTest disabled: no Docker (hermetic container) "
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

    private static byte[] bytes(UUID id) {
        ByteBuffer buf = ByteBuffer.allocate(16);
        buf.putLong(id.getMostSignificantBits());
        buf.putLong(id.getLeastSignificantBits());
        return buf.array();
    }

    private void insertTaxonomy(Connection conn, UUID reasonId, UUID equipmentId,
                                UUID dropdownId, UUID valueId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO master_reasons (id, code, status, sort_order, created_at, updated_at, version)"
                        + " VALUES (?, 'QA_REASON', 'ACTIVE', 7, ?, ?, 3)")) {
            ps.setBytes(1, bytes(reasonId));
            ps.setObject(2, CREATED);
            ps.setObject(3, UPDATED);
            ps.executeUpdate();
        }
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)"
                        + " VALUES (?, 'QA_EQUIPMENT', 'RETIRED', 8, ?, ?, 4)")) {
            ps.setBytes(1, bytes(equipmentId));
            ps.setObject(2, CREATED);
            ps.setObject(3, UPDATED);
            ps.executeUpdate();
        }
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO master_dropdowns (id, code, status, sort_order, created_at, updated_at, version)"
                        + " VALUES (?, 'QA_DROPDOWN', 'ACTIVE', 9, ?, ?, 5)")) {
            ps.setBytes(1, bytes(dropdownId));
            ps.setObject(2, CREATED);
            ps.setObject(3, UPDATED);
            ps.executeUpdate();
        }
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO master_dropdown_values (id, dropdown_id, code, status, sort_order,"
                        + " created_at, updated_at, version)"
                        + " VALUES (?, ?, 'QA_VALUE', 'ACTIVE', 10, ?, ?, 6)")) {
            ps.setBytes(1, bytes(valueId));
            ps.setBytes(2, bytes(dropdownId));
            ps.setObject(3, CREATED);
            ps.setObject(4, UPDATED);
            ps.executeUpdate();
        }
    }

    @Test
    void v167BackfillsTaxonomyRowsWithExactColumnsAndKeepsLegacyTables() throws Exception {
        isolated(url -> {
            flyway(url, "166").migrate();
            UUID reasonId = UUID.randomUUID();
            UUID equipmentId = UUID.randomUUID();
            UUID dropdownId = UUID.randomUUID();
            UUID valueId = UUID.randomUUID();
            int[] legacyCounts = new int[4];
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                insertTaxonomy(conn, reasonId, equipmentId, dropdownId, valueId);
                legacyCounts[0] = count(conn, "master_reasons");
                legacyCounts[1] = count(conn, "equipment");
                legacyCounts[2] = count(conn, "master_dropdowns");
                legacyCounts[3] = count(conn, "master_dropdown_values");
            }
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT id, code, status, sort_order, created_at, updated_at, version"
                                + " FROM platform_reasons WHERE code = 'QA_REASON'");
                        ResultSet rs = ps.executeQuery()) {
                    assertEquals(true, rs.next());
                    assertArrayEquals(bytes(reasonId), rs.getBytes("id"));
                    assertEquals("ACTIVE", rs.getString("status"));
                    assertEquals(7, rs.getInt("sort_order"));
                    assertEquals(CREATED, rs.getObject("created_at", LocalDateTime.class));
                    assertEquals(UPDATED, rs.getObject("updated_at", LocalDateTime.class));
                    assertEquals(3, rs.getInt("version"));
                }
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT id, status, sort_order, version FROM platform_equipment"
                                + " WHERE code = 'QA_EQUIPMENT'");
                        ResultSet rs = ps.executeQuery()) {
                    assertEquals(true, rs.next());
                    assertArrayEquals(bytes(equipmentId), rs.getBytes("id"));
                    assertEquals("RETIRED", rs.getString("status"));
                    assertEquals(8, rs.getInt("sort_order"));
                    assertEquals(4, rs.getInt("version"));
                }
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT v.id, v.dropdown_id, v.sort_order, v.version, d.code"
                                + " FROM platform_dropdown_values v"
                                + " JOIN platform_dropdowns d ON d.id = v.dropdown_id"
                                + " WHERE v.code = 'QA_VALUE'");
                        ResultSet rs = ps.executeQuery()) {
                    assertEquals(true, rs.next());
                    assertArrayEquals(bytes(valueId), rs.getBytes("id"));
                    assertArrayEquals(bytes(dropdownId), rs.getBytes("dropdown_id"));
                    assertEquals("QA_DROPDOWN", rs.getString("code"));
                    assertEquals(10, rs.getInt("sort_order"));
                    assertEquals(6, rs.getInt("version"));
                }
                // Legacy tables are untouched (frozen, not dropped) and every
                // legacy row was copied to the platform tables.
                assertEquals(legacyCounts[0], count(conn, "master_reasons"));
                assertEquals(legacyCounts[1], count(conn, "equipment"));
                assertEquals(legacyCounts[2], count(conn, "master_dropdowns"));
                assertEquals(legacyCounts[3], count(conn, "master_dropdown_values"));
                assertEquals(legacyCounts[0], count(conn, "platform_reasons"));
                assertEquals(legacyCounts[1], count(conn, "platform_equipment"));
                assertEquals(legacyCounts[2], count(conn, "platform_dropdowns"));
                assertEquals(legacyCounts[3], count(conn, "platform_dropdown_values"));
                // The copied CHECK constraints still reject unknown statuses.
                assertThrows(Exception.class, () -> {
                    try (var ps = conn.prepareStatement(
                            "UPDATE platform_reasons SET status = 'BOGUS' WHERE code = 'QA_REASON'")) {
                        ps.executeUpdate();
                    }
                }, "platform_reasons CHECK must reject unknown statuses");
            }
        });
    }

    private static int count(Connection conn, String table) throws Exception {
        try (var statement = conn.createStatement();
                ResultSet rs = statement.executeQuery("SELECT COUNT(*) FROM " + table)) {
            rs.next();
            return rs.getInt(1);
        }
    }
}
