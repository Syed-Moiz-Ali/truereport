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
 * TPL2-02 migration proof (isolated schema, same pattern as
 * TemplateOrganisationOwnershipMigrationTest): migrate to V196, seed a template,
 * migrate to latest (V197) and assert the provenance columns exist, stay NULL
 * for existing rows and accept a clone's source reference.
 */
class TemplateCloneProvenanceMigrationTest {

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
                "TemplateCloneProvenanceMigrationTest disabled: no Docker (hermetic "
                        + "container) and no MIGRATION_TEST_PASSWORD env");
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
    void existingTemplatesKeepNullProvenanceAndClonesCanRecordTheirSource() throws Exception {
        isolated(url -> {
            flyway(url, "196").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,"
                                + "created_at,updated_at,version) VALUES ('legacy-template',"
                                + "'MIGRATION-LEGACY','Legacy','ACTIVE','PLATFORM',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(3, count(sql,
                        "SELECT COUNT(*) FROM information_schema.COLUMNS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='platform_templates'"
                                + " AND COLUMN_NAME IN ('source_template_id',"
                                + "'source_template_version_id','cloned_at')"),
                        "all three provenance columns exist");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_templates WHERE id='legacy-template'"
                                + " AND source_template_id IS NULL"
                                + " AND source_template_version_id IS NULL"
                                + " AND cloned_at IS NULL"),
                        "existing rows keep NULL provenance");

                sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,"
                                + "source_template_id,source_template_version_id,cloned_at,"
                                + "created_at,updated_at,version) VALUES ('clone-template',"
                                + "'MIGRATION-CLONE','Clone','DRAFT','PLATFORM',"
                                + "'legacy-template','version-1',UTC_TIMESTAMP(),"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_templates WHERE id='clone-template'"
                                + " AND source_template_id='legacy-template'"
                                + " AND source_template_version_id='version-1'"
                                + " AND cloned_at IS NOT NULL"),
                        "a clone can record its source template and version");
            }
        });
    }
}
