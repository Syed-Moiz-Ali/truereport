package com.truereport.identity;

import com.truereport.support.HermeticMysql;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.nio.ByteBuffer;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M2-01 V165 proof (isolated schema, same pattern as OrgBackfillMigrationTest):
 * migrate to V164, seed pre-sub-role users (platform_admin true/false), then
 * migrate to latest and assert the backfill + CHECK constraint. Empty-DB
 * migrate-to-latest is covered by applying every migration from scratch.
 */
class PlatformRoleMigrationTest {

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
                "PlatformRoleMigrationTest disabled: no Docker (hermetic container) "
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

    private void seedPreSubRoleUser(Statement sql, int n, boolean platformAdmin) throws Exception {
        UUID id = UUID.fromString("00000000-0000-7000-8000-00000000000" + n);
        try (var ps = sql.getConnection().prepareStatement(
                "INSERT INTO users(id,email,email_normalized,password_hash,display_name,status,platform_admin,created_at,updated_at,version)"
                        + " VALUES (?,?,?,?,?,'ACTIVE',?,UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)")) {
            ps.setBytes(1, bytes(id));
            ps.setString(2, "user" + n + "@example.test");
            ps.setString(3, "USER" + n + "@EXAMPLE.TEST");
            ps.setString(4, "hash");
            ps.setString(5, "User " + n);
            ps.setBoolean(6, platformAdmin);
            ps.executeUpdate();
        }
    }

    private static String platformRoleOf(Connection conn, int n) throws Exception {
        try (var ps = conn.prepareStatement(
                "SELECT platform_role FROM users WHERE email_normalized = ?")) {
            ps.setString(1, "USER" + n + "@EXAMPLE.TEST");
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getString(1) : "<missing>";
            }
        }
    }

    @Test
    void v165BackfillsOwnersAndKeepsOthersNull() throws Exception {
        isolated(url -> {
            flyway(url, "164").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                seedPreSubRoleUser(sql, 1, true);
                seedPreSubRoleUser(sql, 2, false);
                seedPreSubRoleUser(sql, 3, true);
            }
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password)) {
                assertEquals("OWNER", platformRoleOf(conn, 1), "platform_admin=true -> OWNER");
                assertEquals(null, platformRoleOf(conn, 2), "platform_admin=false -> NULL");
                assertEquals("OWNER", platformRoleOf(conn, 3), "platform_admin=true -> OWNER");
                // CHECK rejects values outside the sub-role set.
                assertThrows(Exception.class, () -> {
                    try (var ps = conn.prepareStatement(
                            "UPDATE users SET platform_role = 'BOGUS' "
                                    + "WHERE email_normalized = 'USER1@EXAMPLE.TEST'");
                    ) {
                        ps.executeUpdate();
                    }
                }, "platform_role CHECK must reject unknown roles");
            }
        });
    }

    @Test
    void emptySchemaMigratesToLatest() throws Exception {
        isolated(url -> {
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement();
                    ResultSet rs = sql.executeQuery(
                            "SELECT COUNT(*) FROM information_schema.columns "
                                    + "WHERE table_schema = DATABASE() "
                                    + "AND table_name = 'users' AND column_name = 'platform_role'")) {
                assertTrue(rs.next());
                assertEquals(1, rs.getInt(1));
            }
        });
    }
}
