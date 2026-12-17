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
 * M3-08 V176 proof (isolated schema, same pattern as
 * BillingInvoicesMigrationTest): migrate to V175, then to latest and assert
 * the webhook event table exists empty with (provider, provider_event_id) as
 * the idempotency key - the same event id may recur for another provider, but
 * never twice for one.
 */
class PaymentWebhookMigrationTest {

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
                "PaymentWebhookMigrationTest disabled: no Docker (hermetic container) "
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
    void v176CreatesTheWebhookEventTableWithPerProviderIdempotency() throws Exception {
        isolated(url -> {
            flyway(url, "175").migrate();
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM payment_webhook_events"));

                String insert = "INSERT INTO payment_webhook_events (id, provider,"
                        + " provider_event_id, payload_hash, received_at, processed_at)"
                        + " VALUES (";
                sql.executeUpdate(insert + "UNHEX(REPEAT('01',16)), 'RAZORPAY', 'evt_1',"
                        + " UNHEX(REPEAT('AA',32)), UTC_TIMESTAMP(6), NULL)");
                // Same event id under another provider is a different event...
                sql.executeUpdate(insert + "UNHEX(REPEAT('02',16)), 'STRIPE', 'evt_1',"
                        + " UNHEX(REPEAT('BB',32)), UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))");
                // ...but the same (provider, event id) is rejected - the replay guard.
                assertThrows(Exception.class, () -> sql.executeUpdate(
                                insert + "UNHEX(REPEAT('03',16)), 'RAZORPAY', 'evt_1',"
                                        + " UNHEX(REPEAT('CC',32)), UTC_TIMESTAMP(6), NULL)"),
                        "payment_webhook_events must be unique per provider event");
            }
        });
    }
}
