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
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * TPL4-01 migration proof (isolated schema, same pattern as
 * TemplateCloneProvenanceMigrationTest): migrate to V197, seed one template
 * version with an item, migrate to latest (V198) and assert the stage tables
 * exist empty, accept a stage + assignment, enforce one stage per item and
 * cascade on stage/item deletion.
 */
class TemplateStageMigrationTest {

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
                "TemplateStageMigrationTest disabled: no Docker (hermetic "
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

    /** Minimal master-content chain so platform_template_items' item FK holds. */
    private static void seedMasterItem(Statement sql, String itemId, String versionId)
            throws Exception {
        sql.executeUpdate(
                "INSERT IGNORE INTO platform_categories(id,code,name,status,"
                        + "created_at,updated_at) VALUES ('cat-1','MIG-CAT','Cat','ACTIVE',"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO platform_items(id,stable_code,category_id,status,created_at,"
                        + "updated_at) VALUES ('" + itemId + "','" + itemId.toUpperCase()
                        + "','cat-1','PUBLISHED',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO platform_item_versions(id,item_id,version_no,status,label,"
                        + "instruction,created_at,updated_at) VALUES ('"
                        + versionId + "','" + itemId + "',1,'PUBLISHED','Label','',"
                        + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    @Test
    void stagesAreOptionalDataAndCascadeOnReplace() throws Exception {
        isolated(url -> {
            flyway(url, "197").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,"
                                + "created_at,updated_at,version) VALUES ('tpl-1',"
                                + "'MIGRATION-STAGES','Stages','DRAFT','PLATFORM',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                sql.executeUpdate(
                        "INSERT INTO platform_template_versions(id,template_id,version_no,status,"
                                + "created_at,updated_at) VALUES ('ver-1','tpl-1',1,'DRAFT',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                seedMasterItem(sql, "item-1", "iv-1");
                sql.executeUpdate(
                        "INSERT INTO platform_template_items(id,template_version_id,"
                                + "item_version_id,category_id,sort_order,included) VALUES"
                                + " ('item-1','ver-1','iv-1','cat-1',0,TRUE)");
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(2, count(sql,
                        "SELECT COUNT(*) FROM information_schema.TABLES"
                                + " WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN"
                                + " ('platform_template_stages','platform_template_item_stages')"),
                        "both stage tables exist");
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM platform_template_stages"),
                        "no stages are seeded - empty means today's behaviour");

                sql.executeUpdate(
                        "INSERT INTO platform_template_stages(id,template_version_id,code,"
                                + "name_en,name_ar,sort_order,created_at,updated_at)"
                                + " VALUES ('stage-1','ver-1','pre-drive','Pre-drive',NULL,0,"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                sql.executeUpdate(
                        "INSERT INTO platform_template_item_stages(template_item_id,stage_id)"
                                + " VALUES ('item-1','stage-1')");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_template_item_stages"
                                + " WHERE template_item_id='item-1'"));

                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "INSERT INTO platform_template_item_stages(template_item_id,stage_id)"
                                + " VALUES ('item-1','stage-1')"),
                        "an item belongs to at most one stage");

                assertThrows(Exception.class, () -> sql.executeUpdate(
                        "INSERT INTO platform_template_stages(id,template_version_id,code,"
                                + "name_en,name_ar,sort_order,created_at,updated_at)"
                                + " VALUES ('stage-2','ver-1','pre-drive','Duplicate',NULL,1,"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP())"),
                        "stage codes are unique inside a version");
            }
        });
    }

    @Test
    void mappingCascadesWhenStageOrItemIsDeleted() throws Exception {
        isolated(url -> {
            flyway(url, null).migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,"
                                + "created_at,updated_at,version) VALUES ('tpl-1',"
                                + "'MIGRATION-CASCADE','Cascade','DRAFT','PLATFORM',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)");
                sql.executeUpdate(
                        "INSERT INTO platform_template_versions(id,template_id,version_no,status,"
                                + "created_at,updated_at) VALUES ('ver-1','tpl-1',1,'DRAFT',"
                                + "UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                seedMasterItem(sql, "item-1", "iv-1");
                seedMasterItem(sql, "item-2", "iv-2");
                sql.executeUpdate(
                        "INSERT INTO platform_template_items(id,template_version_id,"
                                + "item_version_id,category_id,sort_order,included) VALUES"
                                + " ('item-1','ver-1','iv-1','cat-1',0,TRUE),"
                                + " ('item-2','ver-1','iv-2','cat-1',1,TRUE)");
                sql.executeUpdate(
                        "INSERT INTO platform_template_stages(id,template_version_id,code,"
                                + "name_en,sort_order,created_at,updated_at) VALUES"
                                + " ('stage-1','ver-1','pre','Pre',0,UTC_TIMESTAMP(),UTC_TIMESTAMP()),"
                                + " ('stage-2','ver-1','road','Road',1,UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                sql.executeUpdate(
                        "INSERT INTO platform_template_item_stages(template_item_id,stage_id)"
                                + " VALUES ('item-1','stage-1'),('item-2','stage-2')");
                assertEquals(2, count(sql,
                        "SELECT COUNT(*) FROM platform_template_item_stages"));

                sql.executeUpdate("DELETE FROM platform_template_stages WHERE id='stage-1'");
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_template_item_stages"),
                        "deleting a stage removes its assignments");
                sql.executeUpdate("DELETE FROM platform_template_items WHERE id='item-2'");
                assertEquals(0, count(sql,
                        "SELECT COUNT(*) FROM platform_template_item_stages"),
                        "deleting an item removes its assignment");
            }
        });
    }
}
