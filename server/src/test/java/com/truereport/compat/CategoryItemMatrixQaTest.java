package com.truereport.compat;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.masterdata.MasterContentService;
import com.truereport.reports.ReportService;
import com.truereport.reports.ReportSnapshotBuilder;
import com.truereport.reports.api.ReportAdminDto;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * C8-01 full-matrix QA (categories-items redesign §31): the immutability row -
 * publishing an item v2 leaves the v1-pinned job's report byte-identical.
 *
 * <p>One v1 job is pinned to a template version and gets a stored report
 * version. The item the template serves is then edited into a draft and
 * published as v2 through the real {@link MasterContentService} path. The test
 * asserts the live item really moved to v2 (non-tautology), while the pinned
 * checklist snapshot, its hash and the served report content stay byte-equal.
 * Runs on the real schema (shared dev database), every mutation inside the
 * rolled-back test transaction.</p>
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
@Transactional
class CategoryItemMatrixQaTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ACTOR = UUID.randomUUID().toString();

    @Autowired private JdbcTemplate jdbc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private MasterContentService master;
    @Autowired private TechnicianInspectionService inspections;
    @Autowired private PlatformJobStore platformJobs;
    @Autowired private ReportService reportService;
    @Autowired private ReportSnapshotBuilder snapshotBuilder;
    @Autowired private PiiCipher pii;

    @Test
    void publishingItemV2LeavesTheV1JobReportByteIdentical() throws Exception {
        String templateVersionId = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String itemVersionId = firstCleanIncludedItemVersionId(templateVersionId);
        String itemId = jdbc.queryForObject(
                "SELECT item_id FROM platform_item_versions WHERE id = ?", String.class,
                itemVersionId);

        UUID workshop = UUID.fromString(dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class)));
        UUID technicianId = UUID.randomUUID();
        String jobId = insertPlatformJob(templateVersionId, workshop, technicianId);

        // Pin the checklist (v1) and store one report version for the job.
        CurrentUser technician = new CurrentUser(technicianId, "c8-tech@test", "TECHNICIAN",
                workshop, null);
        ChecklistDto pinned = inspections.checklist(technician, jobId);
        assertNotNull(pinned.pinned(), "the checklist is pinned on first read");
        String pinJsonBefore = pinnedSnapshot(jobId);
        String pinHashBefore = pinned.pinned().snapshotHash();

        String reportJson = objectMapper.writeValueAsString(snapshotBuilder.build(
                objectMapper.readTree(finalSnapshotJson()), "final-hash"));
        platformJobs.insertReportVersion(jobId, 1, reportJson, sha256Hex(reportJson), ACTOR);

        CurrentUser admin = workshopAdmin(workshop);
        ReportAdminDto reportBefore = reportService.adminForJob(admin, UUID.fromString(jobId));
        String contentBefore = objectMapper.writeValueAsString(reportBefore.content());
        String reportHashBefore = reportBefore.snapshotHash();

        // Publish item v2 through the real service: draft -> publish.
        // Non-en languages are switched off for the gate (rolled back with the
        // test transaction), mirroring MasterdataConfigCoverageTest.
        for (String code : jdbc.queryForList(
                "SELECT code FROM platform_languages WHERE active = TRUE AND code <> 'en'",
                String.class)) {
            jdbc.update("UPDATE platform_languages SET active = FALSE WHERE code = ?", code);
        }
        master.createDraft(platformOwner(), UUID.fromString(itemId));
        String v2 = jdbc.queryForObject("""
                SELECT id FROM platform_item_versions WHERE item_id = ?
                ORDER BY version_no DESC LIMIT 1
                """, String.class, itemId);
        assertNotEquals(itemVersionId, v2, "the draft is a new version");
        master.publish(platformOwner(), UUID.fromString(itemId), UUID.fromString(v2));

        // Non-tautology: the live item really moved to v2 - the pin just ignores it.
        assertEquals(v2, jdbc.queryForObject(
                "SELECT current_published_version_id FROM platform_items WHERE id = ?",
                String.class, itemId));
        assertEquals(itemVersionId, jdbc.queryForObject(
                "SELECT item_version_id FROM platform_template_items WHERE template_version_id = ?"
                        + " AND item_version_id IN (SELECT id FROM platform_item_versions"
                        + " WHERE item_id = ?) LIMIT 1",
                String.class, templateVersionId, itemId),
                "the template keeps serving the v1 item version");

        // The v1 job is untouched: pin, hash and served report are byte-identical.
        assertEquals(pinJsonBefore, pinnedSnapshot(jobId));
        assertEquals(pinHashBefore, inspections.checklist(technician, jobId)
                .pinned().snapshotHash());
        ReportAdminDto reportAfter = reportService.adminForJob(admin, UUID.fromString(jobId));
        assertEquals(reportHashBefore, reportAfter.snapshotHash());
        assertEquals(contentBefore, objectMapper.writeValueAsString(reportAfter.content()),
                "the v1 job report is served byte-identically after the v2 publish");
        assertEquals(reportJson,
                platformJobs.latestReportVersion(jobId).orElseThrow().snapshotJson());
        assertTrue(jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_report_versions WHERE job_id = ?",
                Integer.class, jobId) == 1, "publishing v2 writes no report version");
    }

    // ---------------------------------------------------------------- helpers

    /** First included item of the template whose latest version is published and non-safety-critical. */
    private String firstCleanIncludedItemVersionId(String templateVersionId) {
        List<String> candidates = jdbc.queryForList("""
                SELECT ti.item_version_id FROM platform_template_items ti
                JOIN platform_item_versions v ON v.id = ti.item_version_id
                WHERE ti.template_version_id = ? AND ti.included = TRUE
                  AND v.safety_critical = FALSE
                ORDER BY ti.sort_order
                """, String.class, templateVersionId);
        for (String candidate : candidates) {
            String itemId = jdbc.queryForObject(
                    "SELECT item_id FROM platform_item_versions WHERE id = ?", String.class,
                    candidate);
            String latestStatus = jdbc.queryForObject("""
                    SELECT status FROM platform_item_versions WHERE item_id = ?
                    ORDER BY version_no DESC LIMIT 1
                    """, String.class, itemId);
            if ("PUBLISHED".equals(latestStatus)) {
                return candidate;
            }
        }
        throw new IllegalStateException("no template item with a clean published latest version");
    }

    private String insertPlatformJob(String templateVersionId, UUID workshop, UUID technician) {
        String jobId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_phone,
                 vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                 odometer_value, odometer_unit, transmission, fuel_type, created_by,
                 created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'IN_PROGRESS', 'NOT_SUBMITTED', 'UNPUBLISHED', ?, ?, ?, ?,
                        ?, 'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', ?,
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """, jobId, workshop.toString(), "C8-" + jobId.substring(0, 8),
                templateVersionId, technician.toString(), pii.encrypt("Owner"),
                pii.encrypt("+971500000099"), pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"), technician.toString());
        return jobId;
    }

    private String finalSnapshotJson() {
        return """
                {"reference":"RPT-C8-%s","language":"en","finalizedAt":"2026-12-19T10:00:00Z",
                 "vehicleMake":"Toyota","vehicleModel":"Yaris","vehicleYear":2022,
                 "vehicleVin":"9BWZZZ377VT123456","odometerValue":100,"odometerUnit":"KM",
                 "vehicleType":"SEDAN","transmission":"AUTOMATIC","fuelType":"PETROL",
                 "scope":"FULL","templateVersionNo":1,"workshopName":"Workshop A",
                 "technicianName":"Tech A",
                 "items":[{"item":{"stableCode":"C8-ITM","labelEn":"Brake pedal",
                                    "categoryLabelEn":"Brakes","safetyCritical":false},
                            "assessment":{"resultCode":"DEFECT_FOUND","severityCode":"MINOR",
                                          "generatedNote":"C8 matrix note"},"evidence":[]}]}
                """.formatted(RUN);
    }

    private String pinnedSnapshot(String jobId) {
        return jdbc.queryForObject(
                "SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                String.class, jobId);
    }

    private CurrentUser workshopAdmin(UUID workshop) {
        UUID adminId = UUID.fromString(dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM users WHERE email = 'admin.a@truereport.test'",
                String.class)));
        return new CurrentUser(adminId, "admin.a@truereport.test", "WORKSHOP_ADMIN", workshop,
                null);
    }

    private static CurrentUser platformOwner() {
        return new CurrentUser(UUID.randomUUID(), "platform@test", "PLATFORM_OWNER", null, null);
    }

    private static String dashed(String hex) {
        return hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-"
                + hex.substring(12, 16) + "-" + hex.substring(16, 20) + "-"
                + hex.substring(20);
    }

    private static String sha256Hex(String value) throws Exception {
        return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                .digest(value.getBytes(StandardCharsets.UTF_8)));
    }
}
