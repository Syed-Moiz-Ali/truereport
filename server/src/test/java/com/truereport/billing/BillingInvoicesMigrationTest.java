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
 * M3-03 V175 proof (isolated schema, same pattern as
 * BillingPlansSubscriptionsMigrationTest): migrate to V174, then to latest and
 * assert the invoice/ledger tables exist empty and their constraints hold -
 * status/kind/method CHECKs, the global unique invoice number with NULL drafts,
 * the per-year sequence PK and the organisation FK.
 */
class BillingInvoicesMigrationTest {

    private static final String ORG = "UNHEX(REPEAT('00',16))";
    private static final String SUB = "UNHEX(REPEAT('01',16))";
    private static final String INV = "UNHEX(REPEAT('02',16))";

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
                "BillingInvoicesMigrationTest disabled: no Docker (hermetic container) "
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
    void v175CreatesTheInvoiceLedgerAndEnforcesItsConstraints() throws Exception {
        isolated(url -> {
            flyway(url, "174").migrate();
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Fresh tables, no data migration.
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM invoices"));
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM invoice_lines"));
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM invoice_sequences"));
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM payment_records"));

                sql.executeUpdate(
                        "INSERT INTO organisations(id,name,slug,status,timezone,created_at,updated_at)"
                                + " VALUES (" + ORG + ",'M303 QA Org','m303-qa',"
                                + "'ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                sql.executeUpdate(
                        "INSERT INTO subscriptions (id, organisation_id, plan_id, status,"
                                + " current_period_start, current_period_end, provider,"
                                + " created_at, updated_at, version)"
                                + " VALUES (" + SUB + ", " + ORG + ","
                                + " (SELECT id FROM plans WHERE code = 'STARTER'), 'ACTIVE',"
                                + " UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'MANUAL',"
                                + " UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)");

                String invoiceInsert = "INSERT INTO invoices (id, number, organisation_id,"
                        + " subscription_id, status, subtotal_minor, vat_rate_bps, vat_minor,"
                        + " total_minor, buyer_name, seller_name, period_start, period_end,"
                        + " created_at, updated_at, version) VALUES (";
                sql.executeUpdate(invoiceInsert + INV + ", 'INV-2026-000001', " + ORG + ", "
                        + SUB + ", 'DRAFT', 14900, 500, 745, 15645, 'M303 QA Org', 'TrueReport',"
                        + " '2026-12-01', '2026-12-31', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)");

                // A second DRAFT may carry a NULL number (UNIQUE allows many NULLs)...
                sql.executeUpdate(invoiceInsert + "UNHEX(REPEAT('03',16)), NULL, "
                        + ORG + ", " + SUB + ", 'DRAFT', 1, 500, 0, 1, 'M303 QA Org', 'TrueReport',"
                        + " '2026-12-01', '2026-12-31', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)");
                // ...but an allocated number is globally unique.
                assertThrows(Exception.class, () -> sql.executeUpdate(invoiceInsert
                                + "UNHEX(REPEAT('04',16)), 'INV-2026-000001', " + ORG + ", "
                                + SUB + ", 'DRAFT', 1, 500, 0, 1, 'M303 QA Org', 'TrueReport',"
                                + " '2026-12-01', '2026-12-31', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)"),
                        "invoices.number must stay unique");

                // Status CHECK rejects anything outside the lifecycle.
                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "UPDATE invoices SET status = 'BOGUS' WHERE id = " + INV),
                        "invoices.status CHECK must reject unknown states");

                // Organisation FK.
                assertThrows(Exception.class, () -> sql.executeUpdate(invoiceInsert
                                + "UNHEX(REPEAT('05',16)), NULL, UNHEX(REPEAT('FF',16)), "
                                + SUB + ", 'DRAFT', 1, 500, 0, 1, 'x', 'y',"
                                + " '2026-12-01', '2026-12-31', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)"),
                        "invoices.organisation_id must reference an organisation");

                // Line kinds are constrained.
                sql.executeUpdate("INSERT INTO invoice_lines (id, invoice_id, description,"
                        + " quantity, unit_amount_minor, line_total_minor, kind)"
                        + " VALUES (UNHEX(REPEAT('06',16)), " + INV + ", 'Starter plan', 1,"
                        + " 14900, 14900, 'PLAN')");
                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "INSERT INTO invoice_lines (id, invoice_id, description, quantity,"
                                + " unit_amount_minor, line_total_minor, kind)"
                                + " VALUES (UNHEX(REPEAT('07',16)), " + INV + ", 'bogus', 1, 1, 1,"
                                + " 'BOGUS')"),
                        "invoice_lines.kind CHECK must reject unknown kinds");

                // Manual ledger methods are constrained.
                sql.executeUpdate("INSERT INTO payment_records (id, invoice_id, amount_minor,"
                        + " method, reference, recorded_at)"
                        + " VALUES (UNHEX(REPEAT('08',16)), " + INV + ", 100, 'CASH', 'R1',"
                        + " UTC_TIMESTAMP(6))");
                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "INSERT INTO payment_records (id, invoice_id, amount_minor, method,"
                                + " recorded_at) VALUES (UNHEX(REPEAT('09',16)), " + INV
                                + ", 100, 'BITCOIN', UTC_TIMESTAMP(6))"),
                        "payment_records.method CHECK must reject unknown methods");

                // One sequence row per year.
                sql.executeUpdate("INSERT INTO invoice_sequences (year, last_number)"
                        + " VALUES (2026, 1)");
                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "INSERT INTO invoice_sequences (year, last_number) VALUES (2026, 2)"),
                        "invoice_sequences PK must reject a duplicate year");
            }
        });
    }
}
