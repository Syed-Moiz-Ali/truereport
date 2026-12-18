package com.truereport.demo;

import com.truereport.shared.storage.ObjectStorage;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.UUID;

/**
 * M7-04: deletes everything the demo tenant owns, in FK order, and nothing
 * else. The first statement re-checks {@code organisations.is_demo} for the
 * given organisation id, so a bug in a caller can never wipe a real
 * organisation; every delete is additionally constrained to that
 * organisation's branches (or the organisation id itself).
 *
 * <p>Kept deliberately: the organisation, its branch, the demo users, the
 * trial subscription and the audit trail (append-only evidence, M6-09 keeps
 * it too). Stored evidence/signature files are deleted after their rows.
 */
@Service
public class DemoOrgWiper {

    private static final Logger LOG = LoggerFactory.getLogger(DemoOrgWiper.class);

    private final JdbcTemplate jdbc;
    private final ObjectStorage storage;

    public DemoOrgWiper(JdbcTemplate jdbc, ObjectStorage storage) {
        this.jdbc = jdbc;
        this.storage = storage;
    }

    /** Wipes demo content; returns the number of branch rows that were covered. */
    @Transactional
    public int wipe(UUID organisationId) {
        Integer demo = jdbc.queryForObject(
                "SELECT COUNT(*) FROM organisations WHERE id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND is_demo = TRUE", Integer.class, organisationId.toString());
        if (demo == null || demo != 1) {
            throw new IllegalStateException(
                    "Refusing to wipe a non-demo organisation " + organisationId);
        }
        List<String> branchIds = jdbc.queryForList(
                "SELECT HEX(id) FROM workshops WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))",
                String.class, organisationId.toString()).stream()
                .map(DemoOrgWiper::dashed).toList();
        if (branchIds.isEmpty()) {
            return 0;
        }
        String branches = String.join(",", Collections.nCopies(branchIds.size(), "?"));
        Object[] branchArgs = branchIds.toArray();
        String joinJobs = "SELECT id FROM platform_jobs WHERE workshop_id IN (" + branches + ")";
        String joinVersions = "SELECT id FROM platform_report_versions WHERE job_id IN ("
                + joinJobs + ")";

        // Evidence files first: remember their keys, then delete the rows.
        List<String> files = new ArrayList<>(jdbc.queryForList(
                "SELECT storage_key FROM platform_evidence_assets WHERE job_id IN (" + joinJobs
                        + ")", String.class, branchArgs));
        files.addAll(jdbc.queryForList(
                "SELECT storage_key FROM platform_job_signatures WHERE job_id IN (" + joinJobs
                        + ")", String.class, branchArgs));

        jdbc.update("DELETE FROM platform_assessment_measurements WHERE assessment_id IN "
                + "(SELECT id FROM platform_assessments WHERE job_id IN (" + joinJobs + "))",
                branchArgs);
        jdbc.update("DELETE FROM platform_assessment_issue_values WHERE assessment_id IN "
                + "(SELECT id FROM platform_assessments WHERE job_id IN (" + joinJobs + "))",
                branchArgs);
        jdbc.update("DELETE FROM platform_evidence_derivatives WHERE asset_id IN "
                + "(SELECT id FROM platform_evidence_assets WHERE job_id IN (" + joinJobs + "))",
                branchArgs);
        jdbc.update("DELETE FROM platform_evidence_assets WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_assessments WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_sync_conflicts WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_job_results WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_job_submissions WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_job_signatures WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_job_approvals WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_report_documents WHERE report_version_id IN ("
                + joinVersions + ")", branchArgs);
        jdbc.update("DELETE FROM platform_public_links WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_report_versions WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_job_review_comments WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_job_status_history WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_job_assignments WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_job_checklists WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_job_media WHERE job_id IN (" + joinJobs + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_notifications WHERE workshop_id IN (" + branches + ")",
                branchArgs);
        jdbc.update("DELETE FROM platform_jobs WHERE workshop_id IN (" + branches + ")",
                branchArgs);
        jdbc.update("DELETE FROM usage_counters WHERE organisation_id = "
                + "UNHEX(REPLACE(?, '-', ''))", organisationId.toString());
        for (String file : files) {
            if (file != null && !file.isBlank()) {
                try {
                    storage.delete(file);
                } catch (RuntimeException exception) {
                    LOG.warn("Demo refresh: could not delete stored file {}: {}", file,
                            exception.getMessage());
                }
            }
        }
        LOG.info("Demo refresh: wiped content of demo organisation {} ({} branches)",
                organisationId, branchIds.size());
        return branchIds.size();
    }

    /** BINARY(16) reads as hex; the platform_* tables key on dashed UUID strings. */
    private static String dashed(String hex) {
        String value = hex.toLowerCase(java.util.Locale.ROOT);
        return value.substring(0, 8) + "-" + value.substring(8, 12) + "-"
                + value.substring(12, 16) + "-" + value.substring(16, 20) + "-"
                + value.substring(20);
    }
}
