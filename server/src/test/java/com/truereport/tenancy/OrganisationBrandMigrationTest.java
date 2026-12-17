package com.truereport.tenancy;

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

/**
 * M4-01 migration proof (isolated schema, same pattern as
 * TechnicianCreationTogglesMigrationTest): migrate to V176 (no brand columns),
 * seed an organisation from the pre-brand world, migrate to latest (V177) and
 * assert the five nullable brand columns, no backfill (NULL = platform default),
 * per-organisation round-trips and that clearing reverts to default branding.
 */
class OrganisationBrandMigrationTest {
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
                "OrganisationBrandMigrationTest disabled: no Docker (hermetic container) "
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
                        + " VALUES (UNHEX(REPEAT('" + hexId + "',16)),'Brand QA " + slug + "','"
                        + slug + "','ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) throw new IllegalStateException("no row for " + query);
            return rs.getInt(1);
        }
    }

    @Test
    void brandColumnsExpandOrganisationsWithoutBackfill() throws Exception {
        isolated(url -> {
            flyway(url, "176").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Pre-V177 world: no brand columns exist yet.
                assertEquals(0, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='organisations'"
                                + " AND COLUMN_NAME IN ('brand_name','logo_key','primary_color',"
                                + "'accent_color','support_email')"));
                insertOrg(sql, "00", "brand-qa-one");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Five nullable columns with no default: NULL = inherit platform default.
                assertEquals(5, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='organisations'"
                                + " AND COLUMN_NAME IN ('brand_name','logo_key','primary_color',"
                                + "'accent_color','support_email')"
                                + " AND IS_NULLABLE='YES' AND COLUMN_DEFAULT IS NULL"));
                // Spec §D types: VARCHAR caps + CHAR(7) colors, logo key 255.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='organisations'"
                                + " AND COLUMN_NAME='primary_color' AND DATA_TYPE='char'"
                                + " AND CHARACTER_MAXIMUM_LENGTH=7"));
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='organisations'"
                                + " AND COLUMN_NAME='logo_key'"
                                + " AND CHARACTER_MAXIMUM_LENGTH=255"));

                // No backfill: the pre-existing organisation keeps every NULL.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM organisations WHERE brand_name IS NULL"
                                + " AND logo_key IS NULL AND primary_color IS NULL"
                                + " AND accent_color IS NULL AND support_email IS NULL"));

                // Values round-trip per organisation (one brand profile per org row).
                insertOrg(sql, "01", "brand-qa-two");
                sql.executeUpdate(
                        "UPDATE organisations SET brand_name='Acme Inspect',"
                                + " logo_key='orgs/00000000-0000-0000-0000-000000000000/brand/logo.png',"
                                + " primary_color='#006C49', accent_color='#FFB300',"
                                + " support_email='support@acme.test'"
                                + " WHERE id = UNHEX(REPEAT('00',16))");
                sql.executeUpdate(
                        "UPDATE organisations SET brand_name='Beta Motors'"
                                + " WHERE id = UNHEX(REPEAT('01',16))");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM organisations"
                                + " WHERE brand_name='Acme Inspect' AND primary_color='#006C49'"
                                + " AND accent_color='#FFB300'"
                                + " AND support_email='support@acme.test' AND logo_key IS NOT NULL"));
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM organisations WHERE brand_name='Beta Motors'"
                                + " AND primary_color IS NULL"));

                // Clearing every column is the documented rollback to default branding.
                sql.executeUpdate(
                        "UPDATE organisations SET brand_name=NULL, logo_key=NULL,"
                                + " primary_color=NULL, accent_color=NULL, support_email=NULL"
                                + " WHERE id = UNHEX(REPEAT('00',16))");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM organisations WHERE brand_name IS NULL"
                                + " AND logo_key IS NULL AND primary_color IS NULL"
                                + " AND accent_color IS NULL AND support_email IS NULL"));
            }
        });
    }
}
