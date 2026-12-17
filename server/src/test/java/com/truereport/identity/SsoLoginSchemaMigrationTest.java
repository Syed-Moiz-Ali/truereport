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
import java.sql.SQLException;
import java.sql.Statement;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * M5-09 migration proof (isolated schema, same pattern as
 * OrganisationSsoConfigMigrationTest): migrate to V182 (no SSO identity/state
 * tables), seed an organisation and a user from the pre-M5-09 world, migrate to
 * latest and assert the §D shape of {@code org_sso_identities} plus the
 * single-use state table: unique subject/user pairs per organisation, unique
 * state hash, organisation/user foreign keys and exact MySQL error codes.
 */
class SsoLoginSchemaMigrationTest {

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
                "SsoLoginSchemaMigrationTest disabled: no Docker (hermetic container) "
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
                    "CREATE DATABASE " + schema + " CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
            created = true;
            check.run(server + schema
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
        var config = Flyway.configure()
                .dataSource(url, user, password)
                .locations("classpath:db/migration", "classpath:db/migration-mysql");
        if (target != null) {
            config.target(MigrationVersion.fromVersion(target));
        }
        return config.load();
    }

    private void insertOrg(Statement sql, String hexId, String slug) throws Exception {
        sql.executeUpdate(
                "INSERT INTO organisations(id,name,slug,status,timezone,created_at,updated_at)"
                        + " VALUES (UNHEX(REPEAT('" + hexId + "',16)),'SSO QA " + slug + "','"
                        + slug + "','ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private void insertUser(Statement sql, String hexId, String email) throws Exception {
        sql.executeUpdate(
                "INSERT INTO users(id,email,email_normalized,password_hash,display_name,status,"
                        + "created_at,updated_at) VALUES (UNHEX(REPEAT('" + hexId + "',16)),'"
                        + email + "','" + email + "','hash','SSO QA','ACTIVE',"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) {
                throw new IllegalStateException("no row for " + query);
            }
            return rs.getInt(1);
        }
    }

    private String column(Statement sql, String table, String name, String property)
            throws Exception {
        try (ResultSet rs = sql.executeQuery(
                "SELECT " + property + " FROM information_schema.COLUMNS"
                        + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='" + table + "'"
                        + " AND COLUMN_NAME='" + name + "'")) {
            if (!rs.next()) {
                throw new IllegalStateException("no column " + table + "." + name);
            }
            return rs.getString(1);
        }
    }

    @Test
    void ssoIdentityAndStateTablesExpandWithoutTouchingExistingRows() throws Exception {
        isolated(url -> {
            flyway(url, "182").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM information_schema.TABLES"
                        + " WHERE TABLE_SCHEMA=DATABASE()"
                        + " AND TABLE_NAME IN ('org_sso_identities','sso_login_states')"));
                insertOrg(sql, "00", "sso-qa-one");
                insertOrg(sql, "01", "sso-qa-two");
                insertUser(sql, "02", "sso-qa@example.com");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(2, count(sql, "SELECT COUNT(*) FROM information_schema.TABLES"
                        + " WHERE TABLE_SCHEMA=DATABASE()"
                        + " AND TABLE_NAME IN ('org_sso_identities','sso_login_states')"));

                // §D shape: subject bounded like an IdP sub, user FK, hash 32 bytes.
                assertEquals("190", column(sql, "org_sso_identities", "provider_subject",
                        "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "org_sso_identities", "provider_subject",
                        "IS_NULLABLE"));
                assertEquals("binary", column(sql, "sso_login_states", "state_hash", "DATA_TYPE"));
                assertEquals("32", column(sql, "sso_login_states", "state_hash",
                        "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("YES", column(sql, "sso_login_states", "consumed_at", "IS_NULLABLE"));

                // Identity: one subject and one user per organisation.
                sql.executeUpdate("INSERT INTO org_sso_identities"
                        + "(id,organisation_id,user_id,provider_subject,created_at,updated_at,version)"
                        + " VALUES (UNHEX(REPEAT('03',16)),UNHEX(REPEAT('00',16)),"
                        + "UNHEX(REPEAT('02',16)),'sub-one',UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                assertEquals(1062, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO org_sso_identities"
                                + "(id,organisation_id,user_id,provider_subject,created_at,updated_at)"
                                + " VALUES (UNHEX(REPEAT('04',16)),UNHEX(REPEAT('00',16)),"
                                + "UNHEX(REPEAT('02',16)),'sub-one',UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode(), "same (org, subject) must collide");
                assertEquals(1062, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO org_sso_identities"
                                + "(id,organisation_id,user_id,provider_subject,created_at,updated_at)"
                                + " VALUES (UNHEX(REPEAT('05',16)),UNHEX(REPEAT('00',16)),"
                                + "UNHEX(REPEAT('02',16)),'sub-other',UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode(), "same (org, user) must collide");
                // Another organisation may link the same subject/user independently.
                sql.executeUpdate("INSERT INTO org_sso_identities"
                        + "(id,organisation_id,user_id,provider_subject,created_at,updated_at)"
                        + " VALUES (UNHEX(REPEAT('06',16)),UNHEX(REPEAT('01',16)),"
                        + "UNHEX(REPEAT('02',16)),'sub-one',UTC_TIMESTAMP(),UTC_TIMESTAMP())");

                // State: the hash is the single-use key; expiry is indexed.
                sql.executeUpdate("INSERT INTO sso_login_states"
                        + "(id,state_hash,organisation_id,nonce,redirect_uri,expires_at,"
                        + "created_at,updated_at,version) VALUES (UNHEX(REPEAT('07',16)),"
                        + "UNHEX(REPEAT('AB',32)),UNHEX(REPEAT('00',16)),'nonce-one',"
                        + "'http://localhost:8080/cb',UTC_TIMESTAMP(6) + INTERVAL 10 MINUTE,"
                        + "UTC_TIMESTAMP(6),UTC_TIMESTAMP(6),0)");
                assertEquals(1062, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO sso_login_states"
                                + "(id,state_hash,organisation_id,nonce,redirect_uri,expires_at,"
                                + "created_at,updated_at) VALUES (UNHEX(REPEAT('08',16)),"
                                + "UNHEX(REPEAT('AB',32)),UNHEX(REPEAT('00',16)),'nonce-two',"
                                + "'http://localhost:8080/cb',UTC_TIMESTAMP(6) + INTERVAL 10 MINUTE,"
                                + "UTC_TIMESTAMP(6),UTC_TIMESTAMP(6))"))
                        .getErrorCode(), "same state hash must collide");

                // FKs: neither the org nor the user can be deleted while linked.
                assertEquals(1451, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "DELETE FROM organisations WHERE id = UNHEX(REPEAT('00',16))"))
                        .getErrorCode());
                assertEquals(1451, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "DELETE FROM users WHERE id = UNHEX(REPEAT('02',16))"))
                        .getErrorCode());
                sql.executeUpdate("DELETE FROM org_sso_identities");
                sql.executeUpdate("DELETE FROM sso_login_states");
                sql.executeUpdate("DELETE FROM organisations WHERE id = UNHEX(REPEAT('00',16))");
                sql.executeUpdate("DELETE FROM users WHERE id = UNHEX(REPEAT('02',16))");
            }
        });
    }
}
