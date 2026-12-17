package com.truereport.templates.config;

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
 * JC-03 migration proof (isolated schema, same pattern as JobSourceMigrationTest):
 * migrate to V171, seed a template version from the pre-self-service world,
 * migrate to latest (V172) and assert the DEFAULT, NOT NULL and that the opt-in
 * flag round-trips.
 */
class TemplateSelfServiceMigrationTest {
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
                "TemplateSelfServiceMigrationTest disabled: no Docker (hermetic container) "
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
                "INSERT INTO platform_templates(id,code,name,status,scope,created_at,updated_at)"
                        + " VALUES ('template','MIGRATION-QA','Migration QA','ACTIVE','PLATFORM',"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO platform_template_versions(id,template_id,version_no,status,"
                        + "created_at,updated_at)"
                        + " VALUES ('template-version','template',1,'PUBLISHED',"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) throw new IllegalStateException("no row for " + query);
            return rs.getInt(1);
        }
    }

    @Test
    void selfServiceDefaultsToOffAndRoundTrips() throws Exception {
        isolated(url -> {
            flyway(url, "171").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                seed(sql);
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Pre-existing versions are opted out: admins must enable explicitly.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_template_versions"
                                + " WHERE id='template-version' AND self_service_enabled = FALSE"));

                // NOT NULL with a DEFAULT, so inserts that omit the column keep working.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE()"
                                + " AND TABLE_NAME='platform_template_versions'"
                                + " AND COLUMN_NAME='self_service_enabled'"
                                + " AND IS_NULLABLE='NO' AND COLUMN_DEFAULT IS NOT NULL"));

                // The opt-in flag round-trips.
                sql.executeUpdate(
                        "UPDATE platform_template_versions SET self_service_enabled = TRUE"
                                + " WHERE id='template-version'");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_template_versions"
                                + " WHERE id='template-version' AND self_service_enabled = TRUE"));
            }
        });
    }
}
