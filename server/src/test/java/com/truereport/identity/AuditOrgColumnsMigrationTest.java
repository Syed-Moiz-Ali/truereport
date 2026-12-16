package com.truereport.identity;

import com.truereport.support.HermeticMysql;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M2-02 V166 proof (isolated schema, same pattern as
 * PlatformRoleMigrationTest): platform_audit_events gains nullable
 * organisation_id/workshop_id VARCHAR(36) plus an
 * (organisation_id, occurred_at) index; pre-existing rows keep nulls
 * (forward-only, no backfill of the frozen legacy archive).
 */
class AuditOrgColumnsMigrationTest {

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
                "AuditOrgColumnsMigrationTest disabled: no Docker (hermetic container) "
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

    @Test
    void v166AddsNullableOrgColumnsAndIndexPreservingExistingRows() throws Exception {
        isolated(url -> {
            flyway(url, "165").migrate();
            String seededId = UUID.randomUUID().toString();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    var ps = conn.prepareStatement(
                            "INSERT INTO platform_audit_events "
                                    + "(id, actor_role, action_code, entity_type, entity_id, occurred_at) "
                                    + "VALUES (?, 'PLATFORM_OWNER', 'PRE_V166_PROBE', 'USER', ?, UTC_TIMESTAMP(6))")) {
                ps.setString(1, seededId);
                ps.setString(2, UUID.randomUUID().toString());
                ps.executeUpdate();
            }
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                for (String column : new String[] {"organisation_id", "workshop_id"}) {
                    try (ResultSet rs = sql.executeQuery(
                            "SELECT COLUMN_TYPE, IS_NULLABLE FROM information_schema.columns "
                                    + "WHERE table_schema = DATABASE() "
                                    + "AND table_name = 'platform_audit_events' "
                                    + "AND column_name = '" + column + "'")) {
                        assertTrue(rs.next(), column + " exists");
                        assertEquals("varchar(36)", rs.getString(1).toLowerCase(), column + " type");
                        assertEquals("YES", rs.getString(2), column + " nullable");
                    }
                }
                try (ResultSet rs = sql.executeQuery(
                        "SELECT organisation_id, workshop_id FROM platform_audit_events WHERE id = '"
                                + seededId + "'")) {
                    assertTrue(rs.next());
                    assertNull(rs.getString(1), "existing row keeps null organisation");
                    assertNull(rs.getString(2), "existing row keeps null workshop");
                }
                try (ResultSet rs = sql.executeQuery(
                        "SELECT COUNT(*) FROM information_schema.statistics "
                                + "WHERE table_schema = DATABASE() "
                                + "AND table_name = 'platform_audit_events' "
                                + "AND index_name = 'ix_platform_audit_org_occurred'")) {
                    assertTrue(rs.next());
                    assertTrue(rs.getInt(1) >= 2, "org index present");
                }
                // Scoped inserts work after the migration.
                sql.executeUpdate(
                        "INSERT INTO platform_audit_events "
                                + "(id, action_code, entity_type, entity_id, organisation_id, workshop_id, occurred_at) "
                                + "VALUES ('" + UUID.randomUUID() + "', 'POST_V166_PROBE', 'USER', '"
                                + UUID.randomUUID() + "', '" + UUID.randomUUID() + "', '"
                                + UUID.randomUUID() + "', UTC_TIMESTAMP(6))");
            }
        });
    }

    @Test
    void emptySchemaMigratesToLatestWithOrgColumns() throws Exception {
        isolated(url -> {
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement();
                    ResultSet rs = sql.executeQuery(
                            "SELECT COUNT(*) FROM information_schema.columns "
                                    + "WHERE table_schema = DATABASE() "
                                    + "AND table_name = 'platform_audit_events' "
                                    + "AND column_name IN ('organisation_id', 'workshop_id')")) {
                assertTrue(rs.next());
                assertEquals(2, rs.getInt(1));
            }
        });
    }
}
