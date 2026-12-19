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
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * TPL4-02 migration proof (isolated schema, same pattern as
 * TemplateStageMigrationTest): migrate to V198, seed a template version with
 * two stages, migrate to latest (V199) and assert the prerequisite column is
 * added nullable, old rows stay NULL (no prerequisite = today's behaviour),
 * and a stored prerequisite round-trips.
 */
class StagePrerequisiteMigrationTest {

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
                "StagePrerequisiteMigrationTest disabled: no Docker (hermetic "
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
            check.run(server + schema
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
        var config = Flyway.configure()
                .dataSource(url, user, password)
                .locations("classpath:db/migration", "classpath:db/migration-mysql");
        if (target != null) {
            config.target(MigrationVersion.fromVersion(target));
        }
        return config.load();
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) {
                throw new IllegalStateException("no row for " + query);
            }
            return rs.getInt(1);
        }
    }

    private String text(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) {
                throw new IllegalStateException("no row for " + query);
            }
            return rs.getString(1);
        }
    }

    @Test
    void prerequisiteColumnIsAdditiveAndOldStagesStayNull() throws Exception {
        isolated(url -> {
            flyway(url, "198").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,"
                                + "created_at,updated_at,version) VALUES ('tpl-1',"
                                + "'MIGRATION-PREREQ','Prereq','DRAFT','PLATFORM',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                sql.executeUpdate(
                        "INSERT INTO platform_template_versions(id,template_id,version_no,status,"
                                + "created_at,updated_at) VALUES ('ver-1','tpl-1',1,'DRAFT',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                sql.executeUpdate(
                        "INSERT INTO platform_template_stages(id,template_version_id,code,"
                                + "name_en,sort_order,created_at,updated_at) VALUES"
                                + " ('stage-pre','ver-1','pre','Pre',0,UTC_TIMESTAMP(),UTC_TIMESTAMP()),"
                                + " ('stage-road','ver-1','road','Road',1,UTC_TIMESTAMP(),UTC_TIMESTAMP())");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(2, count(sql,
                        "SELECT COUNT(*) FROM platform_template_stages"
                                + " WHERE prerequisite_stage_code IS NULL"),
                        "existing stages keep no prerequisite");
                sql.executeUpdate(
                        "UPDATE platform_template_stages SET prerequisite_stage_code='pre'"
                                + " WHERE id='stage-road'");
                assertEquals("pre", text(sql,
                        "SELECT prerequisite_stage_code FROM platform_template_stages"
                                + " WHERE id='stage-road'"),
                        "a prerequisite round-trips");
                assertNull(text(sql,
                        "SELECT prerequisite_stage_code FROM platform_template_stages"
                                + " WHERE id='stage-pre'"),
                        "a stage without prerequisite stays NULL");
            }
        });
    }
}
