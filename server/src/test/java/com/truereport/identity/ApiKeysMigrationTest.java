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
 * M5-02 migration proof (isolated schema, same pattern as
 * OrganisationSsoConfigMigrationTest): migrate to V178 (no api_keys table),
 * migrate to latest (V179) and assert the §D shape - hash-only key storage,
 * the unique hash, the org/branch FKs and the (organisation, revoked) index.
 */
class ApiKeysMigrationTest {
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
                "ApiKeysMigrationTest disabled: no Docker (hermetic container) "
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
                        + " VALUES (UNHEX(REPEAT('" + hexId + "',16)),'API key QA " + slug + "','"
                        + slug + "','ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private void insertWorkshop(Statement sql, String hexId, String orgHexId, String name)
            throws Exception {
        sql.executeUpdate(
                "INSERT INTO workshops(id,name,status,timezone,organisation_id,"
                        + " created_at,updated_at) VALUES (UNHEX(REPEAT('" + hexId + "',16)),'"
                        + name + "','ACTIVE','Asia/Dubai',UNHEX(REPEAT('" + orgHexId + "',16)),"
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
                        + " AND TABLE_NAME='api_keys'"
                        + " AND COLUMN_NAME='" + name + "'")) {
            if (!rs.next()) throw new IllegalStateException("no column " + name);
            return rs.getString(1);
        }
    }

    @Test
    void apiKeysTableStoresOnlyHashesAndKeepsTenantFks() throws Exception {
        isolated(url -> {
            flyway(url, "178").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(0, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='api_keys'"));
                insertOrg(sql, "00", "apikey-qa-one");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='api_keys'"));

                // §D shape: opaque hash, display prefix, csv scopes, nullable binding.
                assertEquals("NO", column(sql, "organisation_id", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "workshop_id", "IS_NULLABLE"));
                assertEquals("120", column(sql, "name", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "name", "IS_NULLABLE"));
                assertEquals("12", column(sql, "key_prefix", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "key_prefix", "IS_NULLABLE"));
                assertEquals("binary", column(sql, "key_hash", "DATA_TYPE"));
                assertEquals("32", column(sql, "key_hash", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "key_hash", "IS_NULLABLE"));
                assertEquals("255", column(sql, "scopes", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "scopes", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "expires_at", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "revoked_at", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "last_used_at", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "last_used_ip_hash", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "created_by", "IS_NULLABLE"));

                // key_hash is UNIQUE: one row per raw key, lookup by hash only.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.STATISTICS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='api_keys'"
                                + " AND COLUMN_NAME='key_hash' AND NON_UNIQUE=0"));

                // §D index for the org listing (organisation_id, revoked_at).
                assertEquals(2, count(sql,
                        "SELECT COUNT(*) FROM information_schema.STATISTICS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='api_keys'"
                                + " AND INDEX_NAME='ix_api_keys_organisation_revoked'"));

                // FKs: organisation always, branch only when bound.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.KEY_COLUMN_USAGE"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='api_keys'"
                                + " AND COLUMN_NAME='organisation_id'"
                                + " AND REFERENCED_TABLE_NAME='organisations'"));
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.KEY_COLUMN_USAGE"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='api_keys'"
                                + " AND COLUMN_NAME='workshop_id'"
                                + " AND REFERENCED_TABLE_NAME='workshops'"));

                insertWorkshop(sql, "01", "00", "API key QA branch");
                sql.executeUpdate(
                        "INSERT INTO api_keys(id, organisation_id, workshop_id, name, key_prefix,"
                                + " key_hash, scopes, expires_at, revoked_at, last_used_at,"
                                + " last_used_ip_hash, created_by, created_at, updated_at, version)"
                                + " VALUES (UNHEX(REPEAT('02',16)),UNHEX(REPEAT('00',16)),"
                                + "UNHEX(REPEAT('01',16)),'Kiosk','tr_abcdefghi',UNHEX(REPEAT('aa',32)),"
                                + "'jobs:read,jobs:create',NULL,NULL,NULL,NULL,UNHEX(REPEAT('00',16)),"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM api_keys"
                                + " WHERE organisation_id = UNHEX(REPEAT('00',16))"
                                + " AND workshop_id = UNHEX(REPEAT('01',16))"
                                + " AND key_hash = UNHEX(REPEAT('aa',32))"
                                + " AND key_prefix = 'tr_abcdefghi'"));

                // Org-wide keys are legal: workshop_id stays NULL.
                sql.executeUpdate(
                        "INSERT INTO api_keys(id, organisation_id, name, key_prefix, key_hash,"
                                + " scopes, created_at, updated_at)"
                                + " VALUES (UNHEX(REPEAT('03',16)),UNHEX(REPEAT('00',16)),'Org wide',"
                                + "'tr_zzzzzzzzz',UNHEX(REPEAT('bb',32)),'reports:read',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM api_keys WHERE workshop_id IS NULL"));

                // Hash uniqueness: the same hash cannot be stored twice.
                assertEquals(1062, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO api_keys(id, organisation_id, name, key_prefix, key_hash,"
                                + " scopes, created_at, updated_at)"
                                + " VALUES (UNHEX(REPEAT('04',16)),UNHEX(REPEAT('00',16)),'Dup',"
                                + "'tr_duplicate',UNHEX(REPEAT('aa',32)),'jobs:read',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode());

                // Unknown branch -> FK error (1452), org delete blocked while keys exist.
                assertEquals(1452, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO api_keys(id, organisation_id, workshop_id, name, key_prefix,"
                                + " key_hash, scopes, created_at, updated_at)"
                                + " VALUES (UNHEX(REPEAT('05',16)),UNHEX(REPEAT('00',16)),"
                                + "UNHEX(REPEAT('99',16)),'Ghost','tr_ghostkey1',UNHEX(REPEAT('cc',32)),"
                                + "'jobs:read',UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode());
                assertEquals(1451, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "DELETE FROM organisations WHERE id = UNHEX(REPEAT('00',16))"))
                        .getErrorCode());
                sql.executeUpdate("DELETE FROM api_keys");
                sql.executeUpdate(
                        "DELETE FROM workshops WHERE id = UNHEX(REPEAT('01',16))");
                sql.executeUpdate(
                        "DELETE FROM organisations WHERE id = UNHEX(REPEAT('00',16))");
            }
        });
    }
}
