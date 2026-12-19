package com.truereport.templates;

import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.AssignTechnicianRequest;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.JobDto;
import com.truereport.localization.TranslationGate;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.api.TechnicianDtos.AssessmentRequest;
import com.truereport.technician.api.TechnicianDtos.AssessmentDto;
import com.truereport.technician.api.TechnicianDtos.BlockerDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistItemDto;
import com.truereport.technician.api.TechnicianDtos.CompleteRequest;
import com.truereport.technician.api.TechnicianDtos.SummaryDto;
import com.truereport.templates.config.PlatformTemplateDtos.CreateTemplateRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import com.truereport.templates.config.PlatformTemplateService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL4-02 end-to-end: a road-test stage with a prerequisite stage.
 * <ul>
 *   <li>the prerequisite is validated at save and publish (DAG, no cycles),</li>
 *   <li>a stage whose prerequisite is incomplete only accepts a recorded block
 *       (blocking non-inspection state + reason) - normal results are refused,</li>
 *   <li>a staged non-inspection save always stores a reason,</li>
 *   <li>the recorded block is audited ({@code STAGE_BLOCKED_RECORDED}) and is
 *       not an ITEM_UNABLE_TO_INSPECT completion blocker, while an unrecorded
 *       block and an incomplete prerequisite still block completion.</li>
 * </ul>
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.review.gate=off",
        "truereport.templates.stages.enabled=true",
})
class RoadTestSafetyIntegrationTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private PlatformTemplateService platformTemplates;
    @Autowired
    private WorkshopJobAdminService workshopJobs;
    @Autowired
    private TechnicianInspectionService technicianInspection;
    @Autowired
    private TranslationGate translationGate;

    private final List<String> createdTemplateIds = new ArrayList<>();
    private final List<String> createdJobIds = new ArrayList<>();

    @AfterEach
    void cleanup() {
        for (String jobId : createdJobIds) {
            jdbc.update("""
                    DELETE FROM platform_assessment_measurements
                    WHERE assessment_id IN (SELECT id FROM platform_assessments WHERE job_id = ?)
                    """, jobId);
            jdbc.update("""
                    DELETE FROM platform_assessment_issue_values
                    WHERE assessment_id IN (SELECT id FROM platform_assessments WHERE job_id = ?)
                    """, jobId);
            jdbc.update("DELETE FROM platform_assessments WHERE job_id = ?", jobId);
            jdbc.update("DELETE FROM platform_job_status_history WHERE job_id = ?", jobId);
            jdbc.update("DELETE FROM platform_job_checklists WHERE job_id = ?", jobId);
            jdbc.update("DELETE FROM platform_job_assignments WHERE job_id = ?", jobId);
            jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
        }
        for (String templateId : createdTemplateIds) {
            List<String> versionIds = jdbc.queryForList(
                    "SELECT id FROM platform_template_versions WHERE template_id = ?",
                    String.class, templateId);
            for (String verId : versionIds) {
                jdbc.update("DELETE FROM platform_template_stages WHERE template_version_id = ?",
                        verId);
                jdbc.update("DELETE FROM platform_template_items WHERE template_version_id = ?",
                        verId);
                jdbc.update("DELETE FROM platform_template_categories WHERE template_version_id = ?",
                        verId);
            }
            jdbc.update("UPDATE platform_templates SET current_published_version_id = NULL WHERE id = ?",
                    templateId);
            jdbc.update("DELETE FROM platform_template_versions WHERE template_id = ?", templateId);
            jdbc.update("DELETE FROM content_translation WHERE entity_type = 'TEMPLATE' AND entity_id = ?",
                    templateId);
            jdbc.update("DELETE FROM platform_templates WHERE id = ?", templateId);
        }
    }

    @Test
    void blockedRoadTestIsRecordedWithReasonAndNeverTreatedAsPassed() {
        List<Map<String, Object>> seededItems = jdbc.queryForList("""
                SELECT item_version_id, category_id FROM (
                    SELECT piv.id AS item_version_id, pi.category_id AS category_id,
                           ROW_NUMBER() OVER (PARTITION BY pi.category_id
                                              ORDER BY pi.stable_code) AS rn
                    FROM platform_item_versions piv
                    JOIN platform_items pi ON pi.id = piv.item_id
                    WHERE piv.status = 'PUBLISHED' AND pi.status = 'PUBLISHED'
                ) ranked
                WHERE rn = 1
                ORDER BY category_id
                LIMIT 2
                """);
        assertEquals(2, seededItems.size(), "Two published master items must exist");
        String preItemVersion = seededItems.get(0).get("item_version_id").toString();
        String preCategory = seededItems.get(0).get("category_id").toString();
        String roadItemVersion = seededItems.get(1).get("item_version_id").toString();
        String roadCategory = seededItems.get(1).get("category_id").toString();

        List<Map<String, Object>> memberships = jdbc.queryForList("""
                SELECT LOWER(BIN_TO_UUID(m.workshop_id)) AS workshop_id,
                       LOWER(BIN_TO_UUID(m.user_id)) AS user_id,
                       m.member_role AS role
                FROM workshop_memberships m
                JOIN workshops w ON w.id = m.workshop_id
                WHERE w.status = 'ACTIVE' AND m.status = 'ACTIVE'
                  AND m.member_role IN ('WORKSHOP_ADMIN', 'TECHNICIAN')
                """);
        String workshopId = null;
        String wsAdminId = null;
        String techId = null;
        for (Map<String, Object> row : memberships) {
            String wId = row.get("workshop_id").toString();
            String uId = row.get("user_id").toString();
            String role = row.get("role").toString();
            if (workshopId == null || wId.equals(workshopId)) {
                workshopId = wId;
                if ("WORKSHOP_ADMIN".equals(role) && wsAdminId == null) {
                    wsAdminId = uId;
                } else if ("TECHNICIAN".equals(role) && techId == null) {
                    techId = uId;
                }
            }
        }
        for (Map<String, Object> row : memberships) {
            if (techId == null && "TECHNICIAN".equals(row.get("role").toString())) {
                techId = row.get("user_id").toString();
                workshopId = row.get("workshop_id").toString();
            }
        }
        assertNotNull(workshopId);
        assertNotNull(techId);
        if (wsAdminId == null) {
            wsAdminId = UUID.randomUUID().toString();
        }

        CurrentUser admin = new CurrentUser(UUID.randomUUID(), "admin@test",
                "PLATFORM_ADMIN", null, null);
        CurrentUser wsAdmin = new CurrentUser(UUID.fromString(wsAdminId), "ws@test",
                "WORKSHOP_ADMIN", UUID.fromString(workshopId), null);
        CurrentUser tech = new CurrentUser(UUID.fromString(techId), "tech@test",
                "TECHNICIAN", UUID.fromString(workshopId), null);

        String uniqueCode = "RTS-" + UUID.randomUUID().toString().substring(0, 8);
        var created = platformTemplates.create(admin, new CreateTemplateRequest(
                uniqueCode, "QA Road Safety Template", "QA road safety", Map.of()));
        createdTemplateIds.add(created.id());
        String versionId = created.versions().get(0).id();
        for (String lang : translationGate.liveExtendedLanguages()) {
            for (String field : List.of("name", "description")) {
                jdbc.update("""
                        INSERT INTO content_translation
                            (id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at)
                        VALUES (?, 'TEMPLATE', ?, ?, ?, 'Localized QA', 'AUTHORED', 'REVIEWED', 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                        ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Localized QA', updated_at = CURRENT_TIMESTAMP
                        """, UUID.randomUUID().toString(), created.id(), field, lang);
            }
        }
        platformTemplates.replaceCategories(admin, created.id(), versionId, List.of(
                new TemplateCategoryRequest(preCategory, true, 0),
                new TemplateCategoryRequest(roadCategory, true, 1)));
        platformTemplates.replaceItems(admin, created.id(), versionId,
                List.of(new TemplateItemRequest(preCategory, preItemVersion, true, 0),
                        new TemplateItemRequest(roadCategory, roadItemVersion, true, 1)));

        // 1. A cyclic prerequisite is rejected before it can be stored.
        ApiException cycle = assertThrows(ApiException.class, () ->
                platformTemplates.replaceStages(admin, created.id(), versionId, List.of(
                        new TemplateStageRequest(null, "Pre-drive", null, null,
                                List.of(preItemVersion), "road"),
                        new TemplateStageRequest(null, "Road", null, null,
                                List.of(roadItemVersion), "pre-drive"))));
        assertEquals("TEMPLATE_STAGES_INVALID", cycle.code());

        var version = platformTemplates.replaceStages(admin, created.id(), versionId, List.of(
                new TemplateStageRequest(null, "Pre-drive", null, null,
                        List.of(preItemVersion), null),
                new TemplateStageRequest(null, "Road", null, null,
                        List.of(roadItemVersion), "pre-drive")));
        assertEquals("pre-drive", version.stages().get(1).prerequisiteStageCode());
        platformTemplates.publish(admin, created.id(), versionId);

        String cleanHex = UUID.randomUUID().toString().replace("-", "").replaceAll("[IOQ]", "X");
        String vin = ("9BWZZZ377" + cleanHex).substring(0, 17).toUpperCase();
        JobDto job = workshopJobs.create(wsAdmin, new CreateJobRequest(
                versionId, "QA Road Customer", "+971500000022", "qa-road@test.local",
                vin, "Toyota", "Camry", 2024, "PLT-78",
                1000, "KM", "AUTOMATIC", "PETROL", "en", null, null, true),
                "rts-job-" + uniqueCode);
        createdJobIds.add(job.id());
        workshopJobs.assign(wsAdmin, job.id(),
                new AssignTechnicianRequest(techId, "QA assign", job.version()));
        technicianInspection.decideAssignment(tech, job.id(),
                new com.truereport.technician.api.TechnicianDtos.AssignmentDecisionRequest(
                        technicianInspection.job(tech, job.id()).version(), null), true);

        ChecklistDto checklist = technicianInspection.checklist(tech, job.id());
        assertEquals("pre-drive", checklist.stages().get(1).prerequisiteStageCode(),
                "the prerequisite is frozen into the pin and served");
        ChecklistItemDto preItem = checklist.items().get(0);
        ChecklistItemDto roadItem = checklist.items().get(1);
        assertEquals("pre-drive", preItem.stageCode());
        assertEquals("road", roadItem.stageCode());
        List<String> configuredReasons = jdbc.queryForList("""
                SELECT reason_code FROM platform_item_version_reason_codes
                WHERE item_version_id = ?
                ORDER BY sort_order, reason_code
                """, String.class, roadItem.itemVersionId());
        assertEquals(configuredReasons.stream().distinct().toList(), roadItem.reasonCodes(),
                "the blocked-reason picker serves the item's configured reason codes");

        // 2. The dependent stage is not executable while the prerequisite is
        //    incomplete - even N/A (a final answer) is refused; only a
        //    recorded block is accepted.
        ApiError blocked = saveExpectingError(tech, job.id(), roadItem.itemCode(),
                assessment("NOT_APPLICABLE", "NOT_REQUIRED"));
        assertIssue(blocked.error, "STAGE_PREREQUISITE_INCOMPLETE");

        // 3. A recorded block needs its reason.
        ApiError noReason = saveExpectingError(tech, job.id(), roadItem.itemCode(),
                assessment("COULD_NOT_VERIFY", null));
        assertIssue(noReason.error, "STAGE_BLOCK_REASON_REQUIRED");

        // 4. The block with a reason is accepted and stored, even though the
        //    prerequisite is still incomplete (authorised exception), and it
        //    is audited.
        AssessmentDto blockedSave = technicianInspection.saveAssessment(tech, job.id(),
                roadItem.itemCode(), assessment("COULD_NOT_VERIFY", "VEHICLE_UNSAFE"),
                "rts-block-" + uniqueCode);
        assertEquals("COULD_NOT_VERIFY", blockedSave.resultCode());
        assertEquals("VEHICLE_UNSAFE", blockedSave.reasonCode());
        assertEquals(1, jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_audit_events
                WHERE action_code = 'STAGE_BLOCKED_RECORDED' AND entity_id = ?
                """, Integer.class, job.id()));

        // 5. The recorded block is not an ITEM_UNABLE blocker - it is a warning
        //    (blocked is never a pass, but it is a recorded outcome).
        SummaryDto recorded = technicianInspection.summary(tech, job.id());
        assertFalse(hasBlocker(recorded.blockers(), "ITEM_UNABLE_TO_INSPECT"),
                () -> "recorded block must not block: " + recorded.blockers());
        assertTrue(hasBlocker(recorded.warnings(), "STAGE_BLOCKED_RECORDED"));
        assertTrue(hasBlocker(recorded.blockers(), "ITEM_NOT_ASSESSED"),
                "the prerequisite item is still not done");

        // 6. Finishing the prerequisite stage makes the road stage executable.
        technicianInspection.saveAssessment(tech, job.id(), preItem.itemCode(),
                assessment("NOT_APPLICABLE", "NOT_REQUIRED"),
                "rts-pre-" + uniqueCode);
        AssessmentDto normal = technicianInspection.saveAssessment(tech, job.id(),
                roadItem.itemCode(), assessment("NOT_APPLICABLE", "NOT_REQUIRED"),
                "rts-normal-" + uniqueCode);
        assertEquals("NOT_APPLICABLE", normal.resultCode());

        // 7. Legacy/unrecorded data still blocks: a block without a reason and
        //    an assessed dependent item with an incomplete prerequisite.
        jdbc.update("""
                UPDATE platform_assessments SET result_code = 'COULD_NOT_VERIFY',
                       reason_code = NULL WHERE job_id = ? AND item_code = ?
                """, job.id(), roadItem.itemCode());
        SummaryDto unrecorded = technicianInspection.summary(tech, job.id());
        assertTrue(hasBlocker(unrecorded.blockers(), "STAGE_BLOCK_REASON_REQUIRED"));

        jdbc.update("""
                UPDATE platform_assessments SET result_code = 'NO_ISSUE_OBSERVED',
                       reason_code = NULL WHERE job_id = ? AND item_code = ?
                """, job.id(), roadItem.itemCode());
        jdbc.update("""
                UPDATE platform_assessments SET result_code = 'NOT_CHECKED'
                WHERE job_id = ? AND item_code = ?
                """, job.id(), preItem.itemCode());
        SummaryDto prerequisite = technicianInspection.summary(tech, job.id());
        assertTrue(hasBlocker(prerequisite.blockers(), "STAGE_PREREQUISITE_INCOMPLETE"),
                () -> "an unblocked road stage with an incomplete prerequisite blocks: "
                        + prerequisite.blockers());

        ApiException completion = assertThrows(ApiException.class, () ->
                technicianInspection.complete(tech, job.id(), new CompleteRequest(null),
                        "rts-complete-" + uniqueCode));
        assertEquals("COMPLETION_BLOCKED", completion.code());
        assertTrue(completion.issues().stream()
                        .anyMatch(issue -> "STAGE_PREREQUISITE_INCOMPLETE".equals(issue.code())),
                () -> "completion must name the stage rule: " + completion.issues());
    }

    private AssessmentRequest assessment(String resultCode, String reasonCode) {
        return new AssessmentRequest(null, System.currentTimeMillis(), resultCode, null, null,
                null, null, reasonCode, List.of(), List.of());
    }

    private record ApiError(ApiException error) {
    }

    private ApiError saveExpectingError(CurrentUser tech, String jobId, String itemCode,
                                        AssessmentRequest request) {
        return new ApiError(assertThrows(ApiException.class, () ->
                technicianInspection.saveAssessment(tech, jobId, itemCode, request,
                        "rts-err-" + UUID.randomUUID())));
    }

    private static void assertIssue(ApiException error, String code) {
        assertTrue(error.issues().stream().anyMatch(issue -> code.equals(issue.code())),
                () -> "expected issue " + code + " in " + error.issues());
    }

    private static boolean hasBlocker(List<BlockerDto> rows, String code) {
        return rows != null && rows.stream().anyMatch(row -> code.equals(row.code()));
    }
}
