package db.migration;

import org.flywaydb.core.api.FlywayException;
import org.flywaydb.core.api.migration.BaseJavaMigration;
import org.flywaydb.core.api.migration.Context;

import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

/**
 * M1-04b enforce (founder sign-off 2026-12-16 on docs/qa/m1-04/BACKFILL-REPORT.md):
 * workshops.organisation_id and platform_jobs.organisation_id become NOT NULL.
 *
 * Guard-first: derives any missing job organisation from its workshop, then
 * ABORTS with the offending ids listed if orphans remain (job with no workshop
 * row, workshop with NULL organisation, job/workshop organisation mismatch, or
 * a workshops FK pointing at a missing organisation). platform_jobs has no FK
 * to organisations (VARCHAR(36) vs BINARY(16) worlds — documented deviation);
 * its consistency is the mismatch check below plus NOT NULL.
 * Replay-safe: MODIFY ... NOT NULL on an already-enforced column is a no-op in MySQL.
 */
public class V164__Enforce_org_not_null extends BaseJavaMigration {

    private static final String DASHED_ORG =
            "LOWER(CONCAT(SUBSTRING(HEX(w.organisation_id),1,8),'-',"
                    + "SUBSTRING(HEX(w.organisation_id),9,4),'-',"
                    + "SUBSTRING(HEX(w.organisation_id),13,4),'-',"
                    + "SUBSTRING(HEX(w.organisation_id),17,4),'-',"
                    + "SUBSTRING(HEX(w.organisation_id),21)))";

    @Override
    public void migrate(Context context) throws Exception {
        Connection conn = context.getConnection();

        // Derive-fix: jobs whose workshop exists but organisation_id was never set.
        try (Statement stmt = conn.createStatement()) {
            stmt.executeUpdate(
                    "UPDATE platform_jobs j JOIN workshops w"
                            + " ON w.id = UNHEX(REPLACE(j.workshop_id, '-', ''))"
                            + " SET j.organisation_id = " + DASHED_ORG
                            + " WHERE j.organisation_id IS NULL AND w.organisation_id IS NOT NULL");
        }

        List<String> problems = new ArrayList<>();
        collect(problems, conn,
                "orphan platform_jobs (no matching workshop row)",
                "SELECT j.id FROM platform_jobs j LEFT JOIN workshops w"
                        + " ON w.id = UNHEX(REPLACE(j.workshop_id, '-', '')) WHERE w.id IS NULL");
        collect(problems, conn,
                "workshops with NULL organisation_id",
                "SELECT HEX(id) FROM workshops WHERE organisation_id IS NULL");
        collect(problems, conn,
                "platform_jobs with NULL organisation_id",
                "SELECT id FROM platform_jobs WHERE organisation_id IS NULL");
        collect(problems, conn,
                "platform_jobs whose organisation_id differs from their workshop's organisation",
                "SELECT j.id FROM platform_jobs j JOIN workshops w"
                        + " ON w.id = UNHEX(REPLACE(j.workshop_id, '-', ''))"
                        + " WHERE w.organisation_id IS NOT NULL AND "
                        + "(j.organisation_id IS NULL OR LOWER(j.organisation_id) <> " + DASHED_ORG + ")");
        collect(problems, conn,
                "workshops whose organisation_id references a missing organisation (FK validation)",
                "SELECT HEX(w.id) FROM workshops w LEFT JOIN organisations o ON o.id = w.organisation_id"
                        + " WHERE w.organisation_id IS NOT NULL AND o.id IS NULL");

        if (!problems.isEmpty()) {
            throw new FlywayException(
                    "V164 enforce aborted (no changes applied). Resolve these rows first: "
                            + String.join(" | ", problems));
        }

        try (Statement stmt = conn.createStatement()) {
            stmt.execute("ALTER TABLE workshops MODIFY organisation_id BINARY(16) NOT NULL");
            stmt.execute("ALTER TABLE platform_jobs MODIFY organisation_id VARCHAR(36) NOT NULL");
        }
        System.out.println("ORG_ENFORCE workshops.organisation_id + platform_jobs.organisation_id NOT NULL applied");
    }

    private static void collect(List<String> problems, Connection conn, String label, String sql)
            throws Exception {
        List<String> ids = new ArrayList<>();
        try (Statement stmt = conn.createStatement();
                ResultSet rs = stmt.executeQuery(sql)) {
            while (rs.next()) {
                ids.add(rs.getString(1));
            }
        }
        if (!ids.isEmpty()) {
            String shown = String.join(", ", ids.stream().limit(20).toList());
            problems.add(label + " (" + ids.size() + "): " + shown
                    + (ids.size() > 20 ? ", ..." : ""));
        }
    }
}
