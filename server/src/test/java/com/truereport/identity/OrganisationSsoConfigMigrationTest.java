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
 * M5-01 migration proof (isolated schema, same pattern as
 * OrganisationBrandMigrationTest): migrate to V177 (no SSO table), seed an
 * organisation from the pre-SSO world, migrate to latest (V178) and assert the
 * §D shape - org-keyed one-per-organisation table, ciphertext column, defaults,
 * provider CHECK and the organisation FK.
 */
class OrganisationSsoConfigMigrationTest {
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
                "OrganisationSsoConfigMigrationTest disabled: no Docker (hermetic container) "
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

    private void insertOrg(Statement sql, String hexId, String slug) throws Exception {
        sql.executeUpdate(
                "INSERT INTO organisations(id,name,slug,status,timezone,created_at,updated_at)"
                        + " VALUES (UNHEX(REPEAT('" + hexId + "',16)),'SSO QA " + slug + "','"
                        + slug + "','ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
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
                        + " AND TABLE_NAME='organisation_sso_configs'"
                        + " AND COLUMN_NAME='" + name + "'")) {
            if (!rs.next()) throw new IllegalStateException("no column " + name);
            return rs.getString(1);
        }
    }

    @Test
    void ssoConfigTableExpandsWithoutTouchingOrganisations() throws Exception {
        isolated(url -> {
            flyway(url, "177").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(0, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='organisation_sso_configs'"));
                insertOrg(sql, "00", "sso-qa-one");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='organisation_sso_configs'"));

                // §D shape: organisation_id is the PK/FK, issuer/client required,
                // secret is nullable ciphertext, enabled/jit default FALSE.
                assertEquals("PRI", column(sql, "organisation_id", "COLUMN_KEY"));
                assertEquals("NO", column(sql, "organisation_id", "IS_NULLABLE"));
                assertEquals("255", column(sql, "issuer_url", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "issuer_url", "IS_NULLABLE"));
                assertEquals("190", column(sql, "client_id", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "client_id", "IS_NULLABLE"));
                assertEquals("varbinary", column(sql, "client_secret_enc", "DATA_TYPE"));
                assertEquals("512", column(sql, "client_secret_enc", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("YES", column(sql, "client_secret_enc", "IS_NULLABLE"));
                assertEquals("0", column(sql, "enabled", "COLUMN_DEFAULT"));
                assertEquals("0", column(sql, "jit_provisioning", "COLUMN_DEFAULT"));
                assertEquals("OIDC", column(sql, "provider_type", "COLUMN_DEFAULT"));

                // Organisation FK: deleting a configured org is refused.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.KEY_COLUMN_USAGE"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='organisation_sso_configs'"
                                + " AND COLUMN_NAME='organisation_id'"
                                + " AND REFERENCED_TABLE_NAME='organisations'"));

                // Ciphertext round-trips as opaque bytes.
                sql.executeUpdate(
                        "INSERT INTO organisation_sso_configs(organisation_id, provider_type,"
                                + " issuer_url, client_id, client_secret_enc, scopes, enabled,"
                                + " jit_provisioning, created_by, created_at, updated_at, version)"
                                + " VALUES (UNHEX(REPEAT('00',16)),'OIDC',"
                                + "'https://idp.example.com','client-one',UNHEX('0102030405'),"
                                + "'openid email',TRUE,FALSE,UNHEX(REPEAT('00',16)),"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM organisation_sso_configs"
                                + " WHERE organisation_id = UNHEX(REPEAT('00',16))"
                                + " AND client_secret_enc = UNHEX('0102030405')"
                                + " AND enabled = TRUE AND provider_type = 'OIDC'"));

                // One IdP per org: the PK rejects a second config row.
                assertEquals(1062, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO organisation_sso_configs(organisation_id, issuer_url,"
                                + " client_id, created_at, updated_at)"
                                + " VALUES (UNHEX(REPEAT('00',16)),'https://other.example.com',"
                                + "'client-two',UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode());

                // Provider CHECK: SAML is not a v1 provider.
                insertOrg(sql, "01", "sso-qa-two");
                assertEquals(3819, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO organisation_sso_configs(organisation_id, provider_type,"
                                + " issuer_url, client_id, created_at, updated_at)"
                                + " VALUES (UNHEX(REPEAT('01',16)),'SAML',"
                                + "'https://saml.example.com','client-saml',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode());

                // FK holds: the org cannot be deleted while a config exists.
                assertEquals(1451, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "DELETE FROM organisations WHERE id = UNHEX(REPEAT('00',16))"))
                        .getErrorCode());
                sql.executeUpdate(
                        "DELETE FROM organisation_sso_configs"
                                + " WHERE organisation_id = UNHEX(REPEAT('00',16))");
                sql.executeUpdate(
                        "DELETE FROM organisations WHERE id = UNHEX(REPEAT('00',16))");
            }
        });
    }
}
