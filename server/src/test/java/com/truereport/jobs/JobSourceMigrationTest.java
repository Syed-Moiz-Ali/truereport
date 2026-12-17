package com.truereport.jobs;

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
 * JC-01 migration proof (isolated schema, same pattern as MigrationIntegrityTest):
 * migrate to V170, seed a job from the pre-source world, migrate to latest
 * (V171 expand/backfill/enforce) and assert the backfill, the DEFAULT and the
 * CHECK constraint.
 */
class JobSourceMigrationTest {
    private String server;
    private String user;
    private String password;

    private static final UUID ORG = UUID.fromString("99999999-9999-7999-8999-999999999999");
    private static final UUID WS = UUID.fromString("88888888-8888-7888-8888-888888888888");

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
                "JobSourceMigrationTest disabled: no Docker (hermetic container) "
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

    private static byte[] bytes(UUID id) {
        java.nio.ByteBuffer buf = java.nio.ByteBuffer.allocate(16);
        buf.putLong(id.getMostSignificantBits());
        buf.putLong(id.getLeastSignificantBits());
        return buf.array();
    }

    private void seed(Statement sql) throws Exception {
        sql.executeUpdate(
                "INSERT INTO organisations(id,name,slug,created_at,updated_at)"
                        + " VALUES (X'" + hex(ORG) + "','JC-01 Org','jc-01-org',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO workshops(id,name,status,timezone,created_at,updated_at,version,organisation_id)"
                        + " VALUES (X'" + hex(WS) + "','JC-01 Workshop','ACTIVE','Asia/Dubai',"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0,X'" + hex(ORG) + "')");
        sql.executeUpdate(
                "INSERT INTO platform_templates(id,code,name,status,scope,created_at,updated_at)"
                        + " VALUES ('template','MIGRATION-QA','Migration QA','ACTIVE','PLATFORM',"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO platform_template_versions(id,template_id,version_no,status,created_at,updated_at)"
                        + " VALUES ('template-version','template',1,'PUBLISHED',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    /** Pre-V171 shape: no source column in the column list. */
    private void job(Statement sql, String id) throws Exception {
        sql.executeUpdate(
                "INSERT INTO platform_jobs(id,workshop_id,organisation_id,reference,status,"
                        + "review_status,publication_status,template_version_id,customer_name,"
                        + "customer_phone,vehicle_vin,vehicle_make,vehicle_model,vehicle_year,"
                        + "vehicle_plate,odometer_value,odometer_unit,transmission,fuel_type,"
                        + "consent_granted,created_by,created_at,updated_at)"
                        + " VALUES ('" + id + "','" + WS + "','" + ORG
                        + "','" + id + "','DRAFT','NOT_SUBMITTED','UNPUBLISHED','template-version',"
                        + "'fixture','fixture','fixture','Toyota','Yaris',2022,'fixture',100,'KM',"
                        + "'AUTOMATIC','PETROL',false,'qa',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private void jobWithSource(Statement sql, String id, String source) throws Exception {
        sql.executeUpdate(
                "INSERT INTO platform_jobs(id,workshop_id,organisation_id,reference,status,"
                        + "review_status,publication_status,template_version_id,customer_name,"
                        + "customer_phone,vehicle_vin,vehicle_make,vehicle_model,vehicle_year,"
                        + "vehicle_plate,odometer_value,odometer_unit,transmission,fuel_type,"
                        + "consent_granted,created_by,created_at,updated_at,source)"
                        + " VALUES ('" + id + "','" + WS + "','" + ORG
                        + "','" + id + "','DRAFT','NOT_SUBMITTED','UNPUBLISHED','template-version',"
                        + "'fixture','fixture','fixture','Toyota','Yaris',2022,'fixture',100,'KM',"
                        + "'AUTOMATIC','PETROL',false,'qa',UTC_TIMESTAMP(),UTC_TIMESTAMP(),"
                        + (source == null ? "NULL" : "'" + source + "'") + ")");
    }

    private static String hex(UUID id) {
        StringBuilder sb = new StringBuilder();
        for (byte b : bytes(id)) sb.append(String.format("%02x", b));
        return sb.toString();
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) throw new IllegalStateException("no row for " + query);
            return rs.getInt(1);
        }
    }

    @Test
    void sourceBackfillsExistingRowsAndEnforcesTheAllowedValues() throws Exception {
        isolated(url -> {
            flyway(url, "170").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                seed(sql);
                job(sql, "job-pre-v171");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Existing rows are admin-created (no technician path existed before).
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_jobs WHERE id='job-pre-v171' AND source='ADMIN'"));

                // Column is NOT NULL with DEFAULT 'ADMIN' and a two-value CHECK.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='platform_jobs'"
                                + " AND COLUMN_NAME='source' AND IS_NULLABLE='NO'"
                                + " AND COLUMN_DEFAULT='ADMIN'"));

                // Raw SQL inserts that omit source get the default.
                job(sql, "job-default");
                assertEquals("ADMIN", sourceOf(sql, "job-default"));

                // The technician path's value is accepted.
                jobWithSource(sql, "job-tech", "TECHNICIAN");
                assertEquals("TECHNICIAN", sourceOf(sql, "job-tech"));

                // Anything outside the two values, and explicit NULL, is rejected.
                assertThrows(SQLException.class, () -> jobWithSource(sql, "job-other", "OTHER"));
                assertThrows(SQLException.class, () -> jobWithSource(sql, "job-null", null));
            }
        });
    }

    private String sourceOf(Statement sql, String id) throws Exception {
        try (ResultSet rs =
                sql.executeQuery("SELECT source FROM platform_jobs WHERE id='" + id + "'")) {
            if (!rs.next()) throw new IllegalStateException("missing job " + id);
            return rs.getString(1);
        }
    }
}
