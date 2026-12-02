package db.migration;

import org.flywaydb.core.api.migration.BaseJavaMigration;
import org.flywaydb.core.api.migration.Context;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;

/**
 * Unifies legacy V5 workshop templates (BINARY(16)) into platform_templates*
 * (VARCHAR(36)), restores foreign keys on platform_jobs and
 * platform_job_checklists, and drops legacy template tables/triggers.
 */
public class V146__Unify_templates extends BaseJavaMigration {

    @Override
    public void migrate(Context context) throws Exception {
        Connection conn = context.getConnection();
        try (Statement stmt = conn.createStatement()) {
            if (!columnExists(conn, "platform_templates", "scope")) {
                stmt.execute("""
                        ALTER TABLE platform_templates
                            ADD COLUMN scope VARCHAR(20) NOT NULL DEFAULT 'PLATFORM',
                            ADD COLUMN workshop_id VARCHAR(36) NULL,
                            ADD COLUMN service_type VARCHAR(60) NULL,
                            ADD COLUMN vehicle_type VARCHAR(60) NULL
                        """);
            }
            if (!constraintExists(conn, "platform_templates", "ck_platform_template_scope")) {
                if (constraintExists(conn, "platform_templates", "ck_platform_template_status")) {
                    stmt.execute("ALTER TABLE platform_templates DROP CHECK ck_platform_template_status");
                }
                stmt.execute("""
                        ALTER TABLE platform_templates
                            ADD CONSTRAINT ck_platform_template_status
                                CHECK (status IN ('DRAFT', 'ACTIVE', 'RETIRED')),
                            ADD CONSTRAINT ck_platform_template_scope
                                CHECK (scope IN ('PLATFORM', 'WORKSHOP'))
                        """);
            }
            if (!indexExists(conn, "platform_templates", "ix_platform_templates_scope_workshop")) {
                stmt.execute("""
                        CREATE INDEX ix_platform_templates_scope_workshop
                            ON platform_templates (scope, workshop_id, status)
                        """);
            }

            stmt.execute("""
                    UPDATE platform_templates
                    SET status = 'DRAFT'
                    WHERE status = 'ACTIVE'
                      AND current_published_version_id IS NULL
                    """);

            if (tableExists(conn, "workshop_templates")
                    && tableExists(conn, "template_versions")
                    && tableExists(conn, "template_items")) {
                stmt.execute("""
                        INSERT INTO platform_templates
                            (id, code, name, description, status, current_published_version_id,
                             scope, workshop_id, service_type, vehicle_type, created_at, updated_at, version)
                        SELECT
                            LOWER(BIN_TO_UUID(wt.id)),
                            CONCAT('WS-', UPPER(REPLACE(LOWER(BIN_TO_UUID(wt.id)), '-', ''))),
                            wt.name,
                            wt.description,
                            CASE
                                WHEN wt.status = 'PUBLISHED' THEN 'ACTIVE'
                                WHEN wt.status = 'RETIRED' THEN 'RETIRED'
                                ELSE 'DRAFT'
                            END,
                            NULL,
                            'WORKSHOP',
                            LOWER(BIN_TO_UUID(wt.workshop_id)),
                            wt.service_type,
                            wt.vehicle_type,
                            wt.created_at,
                            wt.updated_at,
                            wt.version
                        FROM workshop_templates wt
                        WHERE NOT EXISTS (
                            SELECT 1 FROM platform_templates pt WHERE pt.id = LOWER(BIN_TO_UUID(wt.id))
                        )
                        """);

                stmt.execute("""
                        INSERT INTO platform_template_versions
                            (id, template_id, version_no, status, published_at, published_by, created_at, updated_at)
                        SELECT
                            LOWER(BIN_TO_UUID(tv.id)),
                            LOWER(BIN_TO_UUID(tv.template_id)),
                            tv.version_no,
                            tv.status,
                            tv.published_at,
                            CASE WHEN tv.published_by IS NULL THEN NULL ELSE LOWER(BIN_TO_UUID(tv.published_by)) END,
                            tv.created_at,
                            COALESCE(tv.published_at, tv.created_at)
                        FROM template_versions tv
                        WHERE NOT EXISTS (
                            SELECT 1 FROM platform_template_versions ptv WHERE ptv.id = LOWER(BIN_TO_UUID(tv.id))
                        )
                        """);

                stmt.execute("""
                        UPDATE platform_templates pt
                        JOIN workshop_templates wt ON pt.id = LOWER(BIN_TO_UUID(wt.id))
                        SET pt.current_published_version_id = LOWER(BIN_TO_UUID(wt.current_published_version_id))
                        WHERE wt.current_published_version_id IS NOT NULL
                          AND pt.current_published_version_id IS NULL
                        """);

                stmt.execute("""
                        INSERT INTO platform_template_categories
                            (id, template_version_id, category_id, sort_order, included)
                        SELECT
                            UUID(),
                            LOWER(BIN_TO_UUID(ti.template_version_id)),
                            pi.category_id,
                            MIN(ti.sort_order),
                            TRUE
                        FROM template_items ti
                        JOIN platform_item_versions piv ON piv.id = LOWER(BIN_TO_UUID(ti.master_item_version_id))
                        JOIN platform_items pi ON pi.id = piv.item_id
                        WHERE ti.included = TRUE
                          AND NOT EXISTS (
                              SELECT 1 FROM platform_template_categories ptc
                              WHERE ptc.template_version_id = LOWER(BIN_TO_UUID(ti.template_version_id))
                                AND ptc.category_id = pi.category_id
                          )
                        GROUP BY ti.template_version_id, pi.category_id
                        """);

                stmt.execute("""
                        INSERT INTO platform_template_items
                            (id, template_version_id, item_version_id, category_id, sort_order, included)
                        SELECT
                            LOWER(BIN_TO_UUID(ti.id)),
                            LOWER(BIN_TO_UUID(ti.template_version_id)),
                            LOWER(BIN_TO_UUID(ti.master_item_version_id)),
                            pi.category_id,
                            ti.sort_order,
                            ti.included
                        FROM template_items ti
                        JOIN platform_item_versions piv ON piv.id = LOWER(BIN_TO_UUID(ti.master_item_version_id))
                        JOIN platform_items pi ON pi.id = piv.item_id
                        WHERE NOT EXISTS (
                            SELECT 1 FROM platform_template_items pti
                            WHERE pti.template_version_id = LOWER(BIN_TO_UUID(ti.template_version_id))
                              AND pti.item_version_id = LOWER(BIN_TO_UUID(ti.master_item_version_id))
                        )
                        """);
            }

            if (constraintExists(conn, "inspection_jobs", "fk_inspection_job_template_version")) {
                stmt.execute("ALTER TABLE inspection_jobs DROP FOREIGN KEY fk_inspection_job_template_version");
            }

            stmt.execute("DROP TRIGGER IF EXISTS trg_template_versions_no_update");
            stmt.execute("DROP TRIGGER IF EXISTS trg_template_versions_no_delete");
            stmt.execute("DROP TRIGGER IF EXISTS trg_template_items_no_insert");
            stmt.execute("DROP TRIGGER IF EXISTS trg_template_items_no_update");
            stmt.execute("DROP TRIGGER IF EXISTS trg_template_items_no_delete");

            stmt.execute("DROP TABLE IF EXISTS template_items");
            stmt.execute("DROP TABLE IF EXISTS template_versions");
            stmt.execute("DROP TABLE IF EXISTS workshop_templates");

            if (!constraintExists(conn, "platform_jobs", "fk_platform_job_template_version")) {
                stmt.execute("""
                        ALTER TABLE platform_jobs
                            ADD CONSTRAINT fk_platform_job_template_version
                            FOREIGN KEY (template_version_id) REFERENCES platform_template_versions (id)
                        """);
            }
            if (!constraintExists(conn, "platform_job_checklists", "fk_platform_job_checklist_template")) {
                stmt.execute("""
                        ALTER TABLE platform_job_checklists
                            ADD CONSTRAINT fk_platform_job_checklist_template
                            FOREIGN KEY (template_version_id) REFERENCES platform_template_versions (id)
                        """);
            }
        }
    }

    private boolean tableExists(Connection conn, String table) throws SQLException {
        return exists(conn, """
                SELECT COUNT(*) FROM information_schema.tables
                WHERE table_schema = DATABASE() AND table_name = ?
                """, table);
    }

    private boolean columnExists(Connection conn, String table, String column) throws SQLException {
        return exists(conn, """
                SELECT COUNT(*) FROM information_schema.columns
                WHERE table_schema = DATABASE() AND table_name = ? AND column_name = ?
                """, table, column);
    }

    private boolean constraintExists(Connection conn, String table, String name) throws SQLException {
        return exists(conn, """
                SELECT COUNT(*) FROM information_schema.table_constraints
                WHERE table_schema = DATABASE() AND table_name = ? AND constraint_name = ?
                """, table, name);
    }

    private boolean indexExists(Connection conn, String table, String index) throws SQLException {
        return exists(conn, """
                SELECT COUNT(*) FROM information_schema.statistics
                WHERE table_schema = DATABASE() AND table_name = ? AND index_name = ?
                """, table, index);
    }

    private boolean exists(Connection conn, String sql, String... args) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            for (int i = 0; i < args.length; i++) {
                ps.setString(i + 1, args[i]);
            }
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() && rs.getInt(1) > 0;
            }
        }
    }
}
