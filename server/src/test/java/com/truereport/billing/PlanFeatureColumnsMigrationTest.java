package com.truereport.billing;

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
 * M5-05 V181 proof (isolated schema, same pattern as
 * BillingPlansSubscriptionsMigrationTest): migrate to V180 (no feature
 * columns), migrate to latest and assert the six additive plan switches,
 * their NOT NULL defaults and the PROPOSED seeded tiers.
 */
class PlanFeatureColumnsMigrationTest {

    private static final String FEATURES = "('sso_enabled','api_keys_enabled',"
            + "'webhooks_enabled','sms_enabled','whatsapp_enabled','push_enabled')";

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
                "PlanFeatureColumnsMigrationTest disabled: no Docker (hermetic container) "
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

    private int featureColumnCount(Statement sql, String predicate) throws Exception {
        return count(sql, "SELECT COUNT(*) FROM information_schema.COLUMNS"
                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='plans'"
                + " AND COLUMN_NAME IN " + FEATURES + " AND " + predicate);
    }

    @Test
    void v181AddsThePlanFeatureSwitchesWithProposedTierSeeds() throws Exception {
        isolated(url -> {
            flyway(url, "180").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM information_schema.COLUMNS"
                        + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='plans'"
                        + " AND COLUMN_NAME IN " + FEATURES));
                assertEquals(3, count(sql, "SELECT COUNT(*) FROM plans"));
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Six additive columns, all NOT NULL (defaults fill existing rows).
                assertEquals(6, featureColumnCount(sql, "1=1"));
                assertEquals(6, featureColumnCount(sql, "IS_NULLABLE='NO'"));

                // The catalogue rows are untouched and the PROPOSED tiers seeded.
                assertEquals(3, count(sql, "SELECT COUNT(*) FROM plans"));
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM plans WHERE code='STARTER'"
                        + " AND sso_enabled=FALSE AND api_keys_enabled=FALSE"
                        + " AND webhooks_enabled=FALSE AND sms_enabled=FALSE"
                        + " AND whatsapp_enabled=FALSE AND push_enabled=TRUE"));
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM plans WHERE code='GROWTH'"
                        + " AND sso_enabled=FALSE AND api_keys_enabled=TRUE"
                        + " AND webhooks_enabled=TRUE AND sms_enabled=TRUE"
                        + " AND whatsapp_enabled=FALSE AND push_enabled=TRUE"));
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM plans WHERE code='ENTERPRISE'"
                        + " AND sso_enabled=TRUE AND api_keys_enabled=TRUE"
                        + " AND webhooks_enabled=TRUE AND sms_enabled=TRUE"
                        + " AND whatsapp_enabled=TRUE AND push_enabled=TRUE"));

                // A new plan that omits the switches gets the documented defaults.
                sql.executeUpdate("INSERT INTO plans (id, code, name, price_minor,"
                        + " included_seats, included_branches, included_jobs_monthly,"
                        + " storage_soft_bytes, deliveries_soft_monthly, created_at,"
                        + " updated_at) VALUES (UNHEX(REPEAT('77',16)),'QA_TIER','QA Tier',"
                        + " 100, 1, 1, 10, 1024, 10, UTC_TIMESTAMP(), UTC_TIMESTAMP())");
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM plans WHERE code='QA_TIER'"
                        + " AND sso_enabled=FALSE AND api_keys_enabled=FALSE"
                        + " AND webhooks_enabled=FALSE AND sms_enabled=FALSE"
                        + " AND whatsapp_enabled=FALSE AND push_enabled=TRUE"));
                sql.executeUpdate("DELETE FROM plans WHERE code='QA_TIER'");
            }
        });
    }
}
