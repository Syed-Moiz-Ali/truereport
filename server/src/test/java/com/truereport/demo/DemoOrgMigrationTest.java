package com.truereport.demo;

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
 * M7-04 migration proof (isolated schema, same pattern as
 * OrganisationBrandMigrationTest): migrate to V188 (no is_demo column), seed an
 * organisation from the pre-demo world, migrate to latest (V189) and assert the
 * NOT NULL DEFAULT FALSE column, its index, the no-backfill default and a
 * TRUE/FALSE round-trip.
 */
class DemoOrgMigrationTest {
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
                "DemoOrgMigrationTest disabled: no Docker (hermetic container) "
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

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) throw new IllegalStateException("no row for " + query);
            return rs.getInt(1);
        }
    }

    @Test
    void v189AddsNotNullDemoFlagDefaultingToFalse() throws Exception {
        isolated(url -> {
            flyway(url, "188").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(0, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='organisations'"
                                + " AND COLUMN_NAME='is_demo'"));
                sql.executeUpdate(
                        "INSERT INTO organisations(id,name,slug,status,timezone,created_at,updated_at)"
                                + " VALUES (UNHEX(REPEAT('00',16)),'Pre-demo QA','pre-demo-qa',"
                                + "'ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // NOT NULL with a FALSE default: existing rows are not demo orgs.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='organisations'"
                                + " AND COLUMN_NAME='is_demo' AND IS_NULLABLE='NO'"
                                + " AND COLUMN_DEFAULT='0'"));
                assertEquals(0, count(sql, "SELECT is_demo FROM organisations"
                        + " WHERE id = UNHEX(REPEAT('00',16))"));
                // Index for the demo lookup.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.STATISTICS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='organisations'"
                                + " AND INDEX_NAME='ix_organisations_is_demo'"));
                // Round-trip.
                sql.executeUpdate(
                        "UPDATE organisations SET is_demo=TRUE WHERE id = UNHEX(REPEAT('00',16))");
                assertEquals(1, count(sql, "SELECT is_demo FROM organisations"
                        + " WHERE id = UNHEX(REPEAT('00',16))"));
            }
        });
    }
}
