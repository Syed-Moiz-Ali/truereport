package com.truereport.push;

import com.truereport.support.HermeticMysql;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * M5-07 migration proof (isolated schema, same pattern as ApiKeysMigrationTest):
 * migrate to V181 (no device_tokens table), migrate to latest (V182) and assert
 * the §D shape - encrypted token + hash only, the (user, platform, hash) unique
 * key, the platform CHECK, the user/org FKs and the (user, active) index.
 */
class DeviceTokensMigrationTest {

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
                "DeviceTokensMigrationTest disabled: no Docker (hermetic container) "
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

    private void seed(Statement sql) throws Exception {
        sql.executeUpdate(
                "INSERT INTO organisations(id,name,slug,status,timezone,created_at,updated_at)"
                        + " VALUES (UNHEX(REPEAT('00',16)),'Push QA Org','push-qa',"
                        + "'ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO users(id,email,email_normalized,password_hash,display_name,status,"
                        + "created_at,updated_at)"
                        + " VALUES (UNHEX(REPEAT('02',16)),'push-qa@truereport.test',"
                        + "'push-qa@truereport.test','hash','Push QA Tech','ACTIVE',"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) throw new IllegalStateException("no row for " + query);
            return rs.getInt(1);
        }
    }

    private String column(Statement sql, String name, String property) throws Exception {
        try (ResultSet rs = sql.executeQuery(
                "SELECT " + property + " FROM information_schema.COLUMNS"
                        + " WHERE TABLE_SCHEMA=DATABASE()"
                        + " AND TABLE_NAME='device_tokens'"
                        + " AND COLUMN_NAME='" + name + "'")) {
            if (!rs.next()) throw new IllegalStateException("no column " + name);
            return rs.getString(1);
        }
    }

    @Test
    void deviceTokensStoreCiphertextAndHashWithTenantFks() throws Exception {
        isolated(url -> {
            flyway(url, "181").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(0, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='device_tokens'"));
                seed(sql);
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='device_tokens'"));

                // §D shape: token ciphertext + hash, never the raw token.
                assertEquals("NO", column(sql, "user_id", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "organisation_id", "IS_NULLABLE"));
                assertEquals("40", column(sql, "app_client", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "app_client", "IS_NULLABLE"));
                assertEquals("16", column(sql, "platform", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("varbinary", column(sql, "token_enc", "DATA_TYPE"));
                assertEquals("1024", column(sql, "token_enc", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "token_enc", "IS_NULLABLE"));
                assertEquals("binary", column(sql, "token_hash", "DATA_TYPE"));
                assertEquals("32", column(sql, "token_hash", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "token_hash", "IS_NULLABLE"));
                assertEquals("NO", column(sql, "active", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "last_seen_at", "IS_NULLABLE"));

                // §D unique key (user_id, platform, token_hash).
                assertEquals(3, count(sql,
                        "SELECT COUNT(*) FROM information_schema.STATISTICS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='device_tokens'"
                                + " AND INDEX_NAME='uk_device_tokens_user_platform_token'"
                                + " AND NON_UNIQUE=0"));

                assertEquals(2, count(sql,
                        "SELECT COUNT(*) FROM information_schema.STATISTICS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='device_tokens'"
                                + " AND INDEX_NAME='ix_device_tokens_user_active'"));

                // FKs: the owning user always, the registration org when known.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.KEY_COLUMN_USAGE"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='device_tokens'"
                                + " AND COLUMN_NAME='user_id'"
                                + " AND REFERENCED_TABLE_NAME='users'"));
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.KEY_COLUMN_USAGE"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='device_tokens'"
                                + " AND COLUMN_NAME='organisation_id'"
                                + " AND REFERENCED_TABLE_NAME='organisations'"));

                sql.executeUpdate(
                        "INSERT INTO device_tokens(id,user_id,organisation_id,app_client,platform,"
                                + "token_enc,token_hash,active,last_seen_at,created_at,updated_at,"
                                + "version) VALUES (UNHEX(REPEAT('03',16)),"
                                + "UNHEX(REPEAT('02',16)),UNHEX(REPEAT('00',16)),'TECHNICIAN',"
                                + "'ANDROID',UNHEX(REPEAT('aa',8)),UNHEX(REPEAT('bb',32)),TRUE,"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM device_tokens"
                                + " WHERE user_id = UNHEX(REPEAT('02',16))"
                                + " AND token_hash = UNHEX(REPEAT('bb',32))"));

                // Same hash on another platform is a different row (§D key).
                sql.executeUpdate(
                        "INSERT INTO device_tokens(id,user_id,app_client,platform,token_enc,"
                                + "token_hash,created_at,updated_at)"
                                + " VALUES (UNHEX(REPEAT('04',16)),UNHEX(REPEAT('02',16)),"
                                + "'TECHNICIAN','IOS',UNHEX(REPEAT('aa',8)),"
                                + "UNHEX(REPEAT('bb',32)),UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                assertEquals(2, count(sql, "SELECT COUNT(*) FROM device_tokens"));

                // (user, platform, hash) is unique.
                assertEquals(1062, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO device_tokens(id,user_id,app_client,platform,token_enc,"
                                + "token_hash,created_at,updated_at)"
                                + " VALUES (UNHEX(REPEAT('05',16)),UNHEX(REPEAT('02',16)),"
                                + "'TECHNICIAN','ANDROID',UNHEX(REPEAT('cc',8)),"
                                + "UNHEX(REPEAT('bb',32)),UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode());

                // §D platform CHECK accepts only ANDROID/IOS/WEB.
                assertEquals(3819, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO device_tokens(id,user_id,app_client,platform,token_enc,"
                                + "token_hash,created_at,updated_at)"
                                + " VALUES (UNHEX(REPEAT('06',16)),UNHEX(REPEAT('02',16)),"
                                + "'TECHNICIAN','BLACKBERRY',UNHEX(REPEAT('cc',8)),"
                                + "UNHEX(REPEAT('dd',32)),UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode());

                // Unknown user -> FK error; user delete blocked while tokens exist.
                assertEquals(1452, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO device_tokens(id,user_id,app_client,platform,token_enc,"
                                + "token_hash,created_at,updated_at)"
                                + " VALUES (UNHEX(REPEAT('07',16)),UNHEX(REPEAT('99',16)),"
                                + "'TECHNICIAN','WEB',UNHEX(REPEAT('cc',8)),"
                                + "UNHEX(REPEAT('ee',32)),UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode());
                assertEquals(1451, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "DELETE FROM users WHERE id = UNHEX(REPEAT('02',16))"))
                        .getErrorCode());
                sql.executeUpdate("DELETE FROM device_tokens");
                sql.executeUpdate("DELETE FROM users WHERE id = UNHEX(REPEAT('02',16))");
                sql.executeUpdate("DELETE FROM organisations WHERE id = UNHEX(REPEAT('00',16))");
            }
        });
    }
}
