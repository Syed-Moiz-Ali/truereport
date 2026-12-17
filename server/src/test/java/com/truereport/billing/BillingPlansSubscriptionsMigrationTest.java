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
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * M3-01 V174 proof (isolated schema, same pattern as
 * TechnicianCreationTogglesMigrationTest): migrate to V173, seed a pre-billing
 * organisation, migrate to latest and assert the plan seed, the trial
 * subscription backfill, its event, and the CHECK/UNIQUE/PK constraints.
 */
class BillingPlansSubscriptionsMigrationTest {

    private static final String ORG = "UNHEX(REPEAT('00',16))";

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
                "BillingPlansSubscriptionsMigrationTest disabled: no Docker (hermetic container) "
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
    void v174SeedsPlansBackfillsTrialSubscriptionAndEnforcesConstraints() throws Exception {
        isolated(url -> {
            flyway(url, "173").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                sql.executeUpdate(
                        "INSERT INTO organisations(id,name,slug,status,timezone,created_at,updated_at)"
                                + " VALUES (" + ORG + ",'Billing QA Org','billing-qa',"
                                + "'ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Three PROPOSED tiers, all active, AED, 5% VAT, founder-confirmable values.
                assertEquals(3, count(sql, "SELECT COUNT(*) FROM plans"));
                assertEquals(3, count(sql, "SELECT COUNT(*) FROM plans"
                        + " WHERE active = TRUE AND currency = 'AED' AND vat_rate_bps = 500"));
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM plans WHERE code = 'STARTER'"
                        + " AND name = 'Starter' AND price_minor = 14900 AND included_branches = 1"
                        + " AND included_seats = 5 AND included_jobs_monthly = 200"
                        + " AND storage_soft_bytes = 10737418240 AND deliveries_soft_monthly = 500"));
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM plans WHERE code = 'GROWTH'"
                        + " AND price_minor = 44900 AND included_branches = 5"
                        + " AND included_seats = 25 AND included_jobs_monthly = 1000"
                        + " AND storage_soft_bytes = 53687091200 AND deliveries_soft_monthly = 2500"));
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM plans WHERE code = 'ENTERPRISE'"
                        + " AND price_minor = 149900 AND included_branches = 999"
                        + " AND included_seats = 100 AND included_jobs_monthly = 5000"
                        + " AND storage_soft_bytes = 268435456000"
                        + " AND deliveries_soft_monthly = 10000"));

                // Existing organisation: one TRIALING Starter subscription, trial = first period.
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM subscriptions s"
                        + " JOIN plans p ON p.id = s.plan_id"
                        + " WHERE s.organisation_id = " + ORG
                        + " AND s.status = 'TRIALING' AND p.code = 'STARTER'"
                        + " AND s.trial_ends_at IS NOT NULL"
                        + " AND s.trial_ends_at = s.current_period_end"
                        + " AND s.grace_ends_at IS NULL AND s.provider = 'MANUAL'"
                        + " AND s.gateway_ref IS NULL"));
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM subscription_events se"
                        + " JOIN subscriptions s ON s.id = se.subscription_id"
                        + " WHERE s.organisation_id = " + ORG
                        + " AND se.event_type = 'SUBSCRIPTION_STARTED'"
                        + " AND se.payload_json IS NOT NULL"));

                // Status CHECK rejects anything outside the lifecycle.
                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "UPDATE subscriptions SET status = 'BOGUS' WHERE organisation_id = " + ORG),
                        "subscriptions.status CHECK must reject unknown states");

                // One subscription per organisation (UNIQUE FK).
                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "INSERT INTO subscriptions (id, organisation_id, plan_id, status,"
                                + " current_period_start, current_period_end, provider,"
                                + " created_at, updated_at, version)"
                                + " VALUES (UNHEX(REPEAT('AA',16)), " + ORG + ","
                                + " (SELECT id FROM plans WHERE code = 'STARTER'), 'TRIALING',"
                                + " UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'MANUAL',"
                                + " UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)"),
                        "a second subscription for the same organisation must be rejected");

                // Plan codes are unique.
                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "INSERT INTO plans (id, code, name, price_minor, included_seats,"
                                + " included_branches, included_jobs_monthly, storage_soft_bytes,"
                                + " deliveries_soft_monthly, created_at, updated_at)"
                                + " VALUES (UNHEX(REPEAT('BB',16)), 'STARTER', 'Duplicate', 1, 1, 1, 1, 1, 1,"
                                + " UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))"),
                        "plans.code must stay unique");

                // Usage counters are keyed by (organisation, period).
                sql.executeUpdate("INSERT INTO usage_counters"
                        + " (organisation_id, period_start, updated_at)"
                        + " VALUES (" + ORG + ", '2026-12-01', UTC_TIMESTAMP(6))");
                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "INSERT INTO usage_counters (organisation_id, period_start, updated_at)"
                                + " VALUES (" + ORG + ", '2026-12-01', UTC_TIMESTAMP(6))"),
                        "usage_counters PK must reject a duplicate period row");
            }
        });
    }

    @Test
    void emptySchemaMigratesToLatestWithOnlyThePlanSeed() throws Exception {
        isolated(url -> {
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(3, count(sql, "SELECT COUNT(*) FROM plans"));
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM subscriptions"));
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM subscription_events"));
            }
        });
    }
}
