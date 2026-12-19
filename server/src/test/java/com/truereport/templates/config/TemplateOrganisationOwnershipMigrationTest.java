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
import java.sql.SQLException;
import java.sql.Statement;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * TPL2-01 migration proof (isolated schema, same pattern as
 * TemplateSelfServiceMigrationTest): migrate to V195, seed a PLATFORM and a
 * WORKSHOP template plus their organisation/workshop, migrate to latest (V196)
 * and assert the backfill (workshop rows get their workshop's organisation,
 * platform rows stay NULL) and the widened scope CHECK.
 */
class TemplateOrganisationOwnershipMigrationTest {
    private static final String ORG_HEX = "aaaaaaaaaaaa7aaa8aaaaaaaaaaaaaaa";
    private static final String WORKSHOP_HEX = "bbbbbbbbbbbb7bbb8bbbbbbbbbbbbbbb";
    private static final String WORKSHOP_UUID = "bbbbbbbb-bbbb-7bbb-8bbb-bbbbbbbbbbbb";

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
                "TemplateOrganisationOwnershipMigrationTest disabled: no Docker (hermetic "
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

    private void seed(Statement sql) throws Exception {
        sql.executeUpdate(
                "INSERT INTO organisations(id,name,slug,status,timezone,created_at,updated_at,version)"
                        + " VALUES (UNHEX('" + ORG_HEX + "'),'QA Org','qa-org','ACTIVE',"
                        + "'Asia/Dubai',UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
        sql.executeUpdate(
                "INSERT INTO workshops(id,name,status,timezone,organisation_id,created_at,"
                        + "updated_at,version) VALUES (UNHEX('" + WORKSHOP_HEX + "'),'QA Workshop',"
                        + "'ACTIVE','Asia/Dubai',UNHEX('" + ORG_HEX + "'),UTC_TIMESTAMP(),"
                        + "UTC_TIMESTAMP(),0)");
        sql.executeUpdate(
                "INSERT INTO platform_templates(id,code,name,status,scope,workshop_id,"
                        + "created_at,updated_at,version) VALUES ('platform-template',"
                        + "'MIGRATION-PLATFORM','Platform','ACTIVE','PLATFORM',NULL,"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
        sql.executeUpdate(
                "INSERT INTO platform_templates(id,code,name,status,scope,workshop_id,"
                        + "created_at,updated_at,version) VALUES ('workshop-template',"
                        + "'MIGRATION-WORKSHOP','Workshop','DRAFT','WORKSHOP','" + WORKSHOP_UUID
                        + "',UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            if (!rs.next()) throw new IllegalStateException("no row for " + query);
            return rs.getInt(1);
        }
    }

    @Test
    void workshopTemplatesGetTheirOrganisationAndPlatformStayGlobal() throws Exception {
        isolated(url -> {
            flyway(url, "195").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                seed(sql);
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_templates WHERE id='workshop-template'"
                                + " AND organisation_id = UNHEX('" + ORG_HEX + "')"),
                        "workshop template is backfilled with its workshop's organisation");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_templates WHERE id='platform-template'"
                                + " AND organisation_id IS NULL"),
                        "platform template stays global");

                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='platform_templates'"
                                + " AND CONSTRAINT_NAME='ck_platform_template_scope'"));
            }

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Valid organisation row.
                sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,organisation_id,"
                                + "created_at,updated_at,version) VALUES ('org-template',"
                                + "'MIGRATION-ORG','Org','DRAFT','ORGANISATION',UNHEX('"
                                + ORG_HEX + "'),UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                // ORGANISATION needs an owner and no branch.
                assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,created_at,"
                                + "updated_at,version) VALUES ('org-no-owner','MIGRATION-ORG2',"
                                + "'Org','DRAFT','ORGANISATION',UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)"));
                assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,workshop_id,"
                                + "organisation_id,created_at,updated_at,version) VALUES "
                                + "('org-with-branch','MIGRATION-ORG3','Org','DRAFT',"
                                + "'ORGANISATION','" + WORKSHOP_UUID + "',UNHEX('" + ORG_HEX
                                + "'),UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)"));
                // PLATFORM is global: no owner, no branch.
                assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,organisation_id,"
                                + "created_at,updated_at,version) VALUES ('platform-owned',"
                                + "'MIGRATION-P2','Platform','DRAFT','PLATFORM',UNHEX('"
                                + ORG_HEX + "'),UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)"));
                // WORKSHOP needs a branch.
                assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,created_at,"
                                + "updated_at,version) VALUES ('workshop-no-branch',"
                                + "'MIGRATION-W2','Workshop','DRAFT','WORKSHOP',UTC_TIMESTAMP(),"
                                + "UTC_TIMESTAMP(),0)"));
                // Unknown scope stays rejected.
                assertThrows(SQLException.class, () -> sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,created_at,"
                                + "updated_at,version) VALUES ('unknown-scope','MIGRATION-X',"
                                + "'X','DRAFT','TENANT',UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)"));
            }
        });
    }
}
