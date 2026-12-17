package com.truereport.webhook;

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
 * M5-04 migration proof (isolated schema, same pattern as
 * ApiKeysMigrationTest): migrate to V179 (no webhook tables), migrate to
 * latest (V180) and assert the §D shape - encrypted secret, csv events,
 * delivery dedupe key, status check, FKs and the due index. The reused
 * platform_outbox_events table (V100) is asserted unchanged.
 */
class WebhooksMigrationTest {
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
                "WebhooksMigrationTest disabled: no Docker (hermetic container) "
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
                        + " VALUES (UNHEX(REPEAT('" + hexId + "',16)),'Webhook QA " + slug + "','"
                        + slug + "','ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) throw new IllegalStateException("no row for " + query);
            return rs.getInt(1);
        }
    }

    private String column(Statement sql, String table, String name, String property)
            throws Exception {
        try (ResultSet rs = sql.executeQuery(
                "SELECT " + property + " FROM information_schema.COLUMNS"
                        + " WHERE TABLE_SCHEMA=DATABASE()"
                        + " AND TABLE_NAME='" + table + "'"
                        + " AND COLUMN_NAME='" + name + "'")) {
            if (!rs.next()) throw new IllegalStateException("no column " + name);
            return rs.getString(1);
        }
    }

    @Test
    void webhookTablesStoreEncryptedSecretsAndDedupeDeliveries() throws Exception {
        isolated(url -> {
            flyway(url, "179").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(0, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME IN ('webhook_subscriptions','webhook_deliveries')"));
                // The V100 outbox is reused as-is: it already exists at V179.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='platform_outbox_events'"));
                insertOrg(sql, "00", "webhook-qa-one");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(2, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME IN ('webhook_subscriptions','webhook_deliveries')"));

                // Subscription §D shape: ciphertext secret, csv events, active flag.
                assertEquals("NO", column(sql, "webhook_subscriptions",
                        "organisation_id", "IS_NULLABLE"));
                assertEquals("500", column(sql, "webhook_subscriptions",
                        "url", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("varbinary", column(sql, "webhook_subscriptions",
                        "secret_enc", "DATA_TYPE"));
                assertEquals("512", column(sql, "webhook_subscriptions",
                        "secret_enc", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "webhook_subscriptions",
                        "secret_enc", "IS_NULLABLE"));
                assertEquals("255", column(sql, "webhook_subscriptions",
                        "events", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("YES", column(sql, "webhook_subscriptions",
                        "description", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "webhook_subscriptions",
                        "created_by", "IS_NULLABLE"));

                // Delivery §D shape: stable event id, payload, status, attempts.
                assertEquals("NO", column(sql, "webhook_deliveries",
                        "subscription_id", "IS_NULLABLE"));
                assertEquals("64", column(sql, "webhook_deliveries",
                        "event_id", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("80", column(sql, "webhook_deliveries",
                        "event_type", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("text", column(sql, "webhook_deliveries",
                        "payload_json", "DATA_TYPE"));
                assertEquals("20", column(sql, "webhook_deliveries",
                        "status", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("NO", column(sql, "webhook_deliveries",
                        "attempts", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "webhook_deliveries",
                        "response_status", "IS_NULLABLE"));
                assertEquals("YES", column(sql, "webhook_deliveries",
                        "next_retry_at", "IS_NULLABLE"));

                // Dedupe: one delivery per (subscription, event).
                assertEquals(2, count(sql,
                        "SELECT COUNT(*) FROM information_schema.STATISTICS"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='webhook_deliveries'"
                                + " AND INDEX_NAME='uk_webhook_deliveries_subscription_event'"
                                + " AND NON_UNIQUE=0"));

                // FKs: org on subscriptions, subscription on deliveries.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.KEY_COLUMN_USAGE"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='webhook_subscriptions'"
                                + " AND COLUMN_NAME='organisation_id'"
                                + " AND REFERENCED_TABLE_NAME='organisations'"));
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.KEY_COLUMN_USAGE"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='webhook_deliveries'"
                                + " AND COLUMN_NAME='subscription_id'"
                                + " AND REFERENCED_TABLE_NAME='webhook_subscriptions'"));

                sql.executeUpdate(
                        "INSERT INTO webhook_subscriptions(id, organisation_id, url, secret_enc,"
                                + " events, active, description, created_by, created_at,"
                                + " updated_at, version)"
                                + " VALUES (UNHEX(REPEAT('01',16)),UNHEX(REPEAT('00',16)),"
                                + "'https://hooks.example.com/tr',UNHEX(REPEAT('aa',8)),"
                                + "'JOB_CREATED,REPORT_READY',TRUE,NULL,UNHEX(REPEAT('00',16)),"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                sql.executeUpdate(
                        "INSERT INTO webhook_deliveries(id, subscription_id, event_id,"
                                + " event_type, payload_json, status, attempts, created_at,"
                                + " updated_at, version)"
                                + " VALUES (UNHEX(REPEAT('02',16)),UNHEX(REPEAT('01',16)),"
                                + "'event-1','JOB_CREATED','{}','PENDING',0,"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM webhook_deliveries"));

                // Same (subscription, event) cannot be stored twice.
                assertEquals(1062, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO webhook_deliveries(id, subscription_id, event_id,"
                                + " event_type, payload_json, status, attempts, created_at,"
                                + " updated_at, version)"
                                + " VALUES (UNHEX(REPEAT('03',16)),UNHEX(REPEAT('01',16)),"
                                + "'event-1','JOB_CREATED','{}','PENDING',0,"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)"))
                        .getErrorCode());

                // Status is constrained to the four delivery states.
                assertEquals(3819, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO webhook_deliveries(id, subscription_id, event_id,"
                                + " event_type, payload_json, status, attempts, created_at,"
                                + " updated_at, version)"
                                + " VALUES (UNHEX(REPEAT('04',16)),UNHEX(REPEAT('01',16)),"
                                + "'event-2','JOB_CREATED','{}','PROCESSING',0,"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)"))
                        .getErrorCode());

                // Unknown org -> FK error; org delete blocked while subscriptions exist.
                assertEquals(1452, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO webhook_subscriptions(id, organisation_id, url, secret_enc,"
                                + " events, active, created_at, updated_at)"
                                + " VALUES (UNHEX(REPEAT('05',16)),UNHEX(REPEAT('99',16)),"
                                + "'https://hooks.example.com/x',UNHEX(REPEAT('bb',8)),"
                                + "'JOB_CREATED',TRUE,UTC_TIMESTAMP(),UTC_TIMESTAMP())"))
                        .getErrorCode());
                assertEquals(1451, assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "DELETE FROM organisations WHERE id = UNHEX(REPEAT('00',16))"))
                        .getErrorCode());

                // The reused outbox table keeps its V100 shape.
                assertEquals("36", column(sql, "platform_outbox_events",
                        "id", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("80", column(sql, "platform_outbox_events",
                        "event_type", "CHARACTER_MAXIMUM_LENGTH"));
                assertEquals("20", column(sql, "platform_outbox_events",
                        "status", "CHARACTER_MAXIMUM_LENGTH"));

                sql.executeUpdate("DELETE FROM webhook_deliveries");
                sql.executeUpdate("DELETE FROM webhook_subscriptions");
                sql.executeUpdate("DELETE FROM organisations");
            }
        });
    }
}
