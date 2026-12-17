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
 * JC-04 migration proof (isolated schema, same pattern as
 * TemplateSelfServiceMigrationTest): migrate to V172, seed a workshop, a user
 * and a membership from the pre-toggle world, migrate to latest (V173) and
 * assert the defaults (branch ON, membership NULL = inherit) and that both
 * values round-trip.
 */
class TechnicianCreationTogglesMigrationTest {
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
                "TechnicianCreationTogglesMigrationTest disabled: no Docker (hermetic container) "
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

    private void seed(Statement sql) throws Exception {
        sql.executeUpdate(
                "INSERT INTO organisations(id,name,slug,status,timezone,created_at,updated_at)"
                        + " VALUES (UNHEX(REPEAT('00',16)),'Migration QA Org','migration-qa',"
                        + "'ACTIVE','Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO workshops(id,name,status,timezone,organisation_id,"
                        + "created_at,updated_at)"
                        + " VALUES (UNHEX(REPEAT('01',16)),'Migration QA','ACTIVE','Asia/Dubai',"
                        + "UNHEX(REPEAT('00',16)),UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO users(id,email,email_normalized,password_hash,display_name,status,"
                        + "created_at,updated_at)"
                        + " VALUES (UNHEX(REPEAT('02',16)),'migration@truereport.test',"
                        + "'migration@truereport.test','hash','Migration Tech','ACTIVE',"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO workshop_memberships(id,workshop_id,user_id,member_role,status,"
                        + "is_primary,created_at,updated_at)"
                        + " VALUES (UNHEX(REPEAT('03',16)),UNHEX(REPEAT('01',16)),"
                        + "UNHEX(REPEAT('02',16)),'TECHNICIAN','ACTIVE',TRUE,"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) throw new IllegalStateException("no row for " + query);
            return rs.getInt(1);
        }
    }

    @Test
    void branchDefaultsOnAndOverrideDefaultsToInherit() throws Exception {
        isolated(url -> {
            flyway(url, "172").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                seed(sql);
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Existing branches keep today's behaviour: technicians can create.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM workshops"
                                + " WHERE technician_create_jobs = TRUE"));

                // NOT NULL with a DEFAULT, so inserts that omit it keep working.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='workshops'"
                                + " AND COLUMN_NAME='technician_create_jobs'"
                                + " AND IS_NULLABLE='NO' AND COLUMN_DEFAULT IS NOT NULL"));

                // Existing memberships inherit (NULL), with no default forcing a value.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM workshop_memberships"
                                + " WHERE can_create_jobs IS NULL"));
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='workshop_memberships'"
                                + " AND COLUMN_NAME='can_create_jobs'"
                                + " AND IS_NULLABLE='YES' AND COLUMN_DEFAULT IS NULL"));

                // Both values round-trip: branch off, override on, then clear.
                sql.executeUpdate(
                        "UPDATE workshops SET technician_create_jobs = FALSE"
                                + " WHERE id = UNHEX(REPEAT('01',16))");
                sql.executeUpdate(
                        "UPDATE workshop_memberships SET can_create_jobs = TRUE"
                                + " WHERE id = UNHEX(REPEAT('03',16))");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM workshops WHERE technician_create_jobs = FALSE"));
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM workshop_memberships"
                                + " WHERE can_create_jobs = TRUE"));
                sql.executeUpdate(
                        "UPDATE workshop_memberships SET can_create_jobs = NULL"
                                + " WHERE id = UNHEX(REPEAT('03',16))");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM workshop_memberships"
                                + " WHERE can_create_jobs IS NULL"));
            }
        });
    }
}
