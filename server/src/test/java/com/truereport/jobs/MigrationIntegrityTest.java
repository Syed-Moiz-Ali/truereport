package com.truereport.jobs;

import com.truereport.support.HermeticMysql;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import java.sql.*;
import java.util.UUID;
import static org.junit.jupiter.api.Assertions.*;

/**
 * Real MySQL isolated-schema checks; never cleans or migrates the application's schema.
 * M0-09: runs against the hermetic Testcontainers MySQL when Docker is
 * available (CI), or the legacy MIGRATION_TEST_* env connection when set;
 * otherwise the test aborts (skipped) — it must never silently pass.
 * Covers BOTH flyway locations (db/migration + db/migration-mysql).
 */
class MigrationIntegrityTest {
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
                "MigrationIntegrityTest disabled: no Docker (hermetic container) "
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
                if (!schema.matches("truereport_qa_migration_[a-f0-9]{32}"))
                    throw new IllegalStateException("Unsafe test schema");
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

    @Test
    void allMigrationsApplyToEmptyDatabaseAndValidateOnSecondPass() throws Exception {
        isolated(url -> {
            var flyway = flyway(url, null);
            assertTrue(flyway.migrate().migrationsExecuted > 0);
            flyway.validate();
            assertEquals(0, flyway.migrate().migrationsExecuted);
        });
    }

    @Test
    void publicationRepairPreservesUnsafeAndDuplicateRowsWithOneDeterministicSurvivor()
            throws Exception {
        isolated(url -> {
            flyway(url, "146").migrate();
            try (var connection = DriverManager.getConnection(url, user, password);
                    var sql = connection.createStatement()) {
                sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,created_at,updated_at) VALUES ('template','MIGRATION-QA','Migration QA','ACTIVE','PLATFORM',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                sql.executeUpdate(
                        "INSERT INTO platform_template_versions(id,template_id,version_no,status,created_at,updated_at) VALUES ('template-version','template',1,'PUBLISHED',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                // M1-04b: fixture jobs need a real workshop row so the V163 backfill
                // can link them and the V164 enforce guard passes on migrate-to-latest.
                sql.executeUpdate(
                        "INSERT INTO workshops(id,name,status,timezone,created_at,updated_at,version) VALUES (UNHEX('aaaaaaaaaaaa7aaa8aaaaaaaaaaaaaaa'),'QA Workshop','ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                for (String job : new String[] {"approved", "unsafe"}) {
                    sql.executeUpdate(
                            "INSERT INTO platform_jobs(id,workshop_id,reference,status,review_status,publication_status,template_version_id,customer_name,customer_phone,vehicle_vin,vehicle_make,vehicle_model,vehicle_year,vehicle_plate,odometer_value,odometer_unit,transmission,fuel_type,consent_granted,created_by,created_at,updated_at) VALUES ('"
                                    + job
                                    + "','aaaaaaaa-aaaa-7aaa-8aaa-aaaaaaaaaaaa','"
                                    + job
                                    + "','"
                                    + (job.equals("approved") ? "PUBLISHED" : "DRAFT")
                                    + "','"
                                    + (job.equals("approved") ? "APPROVED" : "NOT_SUBMITTED")
                                    + "','PUBLISHED','template-version','fixture','fixture','fixture','Toyota','Yaris',2022,'fixture',100,'KM','AUTOMATIC','PETROL',"
                                    + job.equals("approved")
                                    + ",'qa',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                    sql.executeUpdate(
                            "INSERT INTO platform_report_versions(id,job_id,version_no,snapshot_json,snapshot_hash,created_by,created_at) VALUES ('version-"
                                    + job
                                    + "','"
                                    + job
                                    + "',1,'{}','fixture','qa',UTC_TIMESTAMP())");
                }
                sql.executeUpdate(
                        "INSERT INTO platform_public_links(id,job_id,report_version_id,token_hash,status,created_at,updated_at) VALUES ('older','approved','version-approved','older','ACTIVE','2026-01-01','2026-01-01'),('newer','approved','version-approved','newer','ACTIVE','2026-01-02','2026-01-02'),('unsafe','unsafe','version-unsafe','unsafe','ACTIVE','2026-01-01','2026-01-01')");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();
            try (var connection = DriverManager.getConnection(url, user, password);
                    var sql = connection.createStatement()) {
                try (var rows = sql.executeQuery("SELECT COUNT(*) FROM platform_public_links")) {
                    assertTrue(rows.next());
                    assertEquals(3, rows.getInt(1));
                }
                try (var rows =
                        sql.executeQuery(
                                "SELECT id,expires_at FROM platform_public_links WHERE status='ACTIVE'")) {
                    assertTrue(rows.next());
                    assertEquals("newer", rows.getString(1));
                    assertNotNull(rows.getTimestamp(2));
                    assertFalse(rows.next());
                }
                try (var rows =
                        sql.executeQuery(
                                "SELECT COUNT(*) FROM platform_public_links WHERE status='REVOKED' AND revoked_at IS NOT NULL AND revocation_reason IS NOT NULL")) {
                    assertTrue(rows.next());
                    assertEquals(2, rows.getInt(1));
                }
                assertThrows(
                        SQLException.class,
                        () ->
                                sql.executeUpdate(
                                        "INSERT INTO platform_public_links(id,job_id,report_version_id,token_hash,status,created_at,updated_at) VALUES ('duplicate','approved','version-approved','duplicate','ACTIVE',UTC_TIMESTAMP(),UTC_TIMESTAMP())"));
            }
        });
    }
}
