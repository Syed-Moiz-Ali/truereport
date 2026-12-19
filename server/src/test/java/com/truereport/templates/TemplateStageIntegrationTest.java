package com.truereport.templates;

import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.AssignTechnicianRequest;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.JobDto;
import com.truereport.localization.TranslationGate;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistItemDto;
import com.truereport.templates.api.TemplateDetailDto;
import com.truereport.templates.api.TemplateDraftRequest;
import com.truereport.templates.config.PlatformTemplateDtos.CreateTemplateRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateVersionDto;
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
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL4-01 end-to-end: optional stages are saved on a draft version, validated
 * at publish (every included item staged once), copied into a new draft,
 * frozen into the technician checklist pin and served additively per item.
 * A version without stages keeps the pre-TPL4 behaviour (separate assertion
 * in {@link TemplateStageValidatorTest}).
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
class TemplateStageIntegrationTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private PlatformTemplateService platformTemplates;
    @Autowired
    private WorkshopTemplateService workshopTemplates;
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
    void stagesValidateAtPublishCopyIntoDraftsAndFreezeInThePin() {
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
        String itemVer1 = seededItems.get(0).get("item_version_id").toString();
        String cat1 = seededItems.get(0).get("category_id").toString();
        String itemVer2 = seededItems.get(1).get("item_version_id").toString();
        String cat2 = seededItems.get(1).get("category_id").toString();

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
            if (workshopId == null) {
                workshopId = wId;
            }
            if (wId.equals(workshopId)) {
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
        CurrentUser tech = new CurrentUser(UUID.fromString(techId), "tech@test",
                "TECHNICIAN", UUID.fromString(workshopId), null);

        String uniqueCode = "STG-" + UUID.randomUUID().toString().substring(0, 8);
        var created = platformTemplates.create(admin, new CreateTemplateRequest(
                uniqueCode, "QA Stage Template", "QA stage desc", Map.of()));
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
                new TemplateCategoryRequest(cat1, true, 0),
                new TemplateCategoryRequest(cat2, true, 1)));
        TemplateVersionDto version = platformTemplates.replaceItems(admin, created.id(), versionId,
                List.of(new TemplateItemRequest(cat1, itemVer1, true, 0),
                        new TemplateItemRequest(cat2, itemVer2, true, 1)));
        assertTrue(version.stages().isEmpty(), "stages are optional and start empty");
        assertTrue(version.stagesEnabled(), "the deployment flag is served");

        // 1. Two stages, second item assigned to the second stage only.
        version = platformTemplates.replaceStages(admin, created.id(), versionId, List.of(
                new TemplateStageRequest(null, "Pre-drive", "قبل القيادة", null,
                        List.of(itemVer1)),
                new TemplateStageRequest(null, "Road", null, null, List.of(itemVer2))));
        assertEquals(2, version.stages().size());
        TemplateStageView pre = version.stages().get(0);
        TemplateStageView road = version.stages().get(1);
        assertEquals("pre-drive", pre.code());
        assertEquals("road", road.code());
        assertEquals(List.of(itemVer1), pre.itemVersionIds());
        assertEquals("قبل القيادة", pre.nameAr());

        // 2. Rename keeps the generated code (id round-trips).
        version = platformTemplates.replaceStages(admin, created.id(), versionId, List.of(
                new TemplateStageRequest(pre.id(), "Before driving", null, null,
                        List.of(itemVer1)),
                new TemplateStageRequest(road.id(), "Road", null, null, List.of(itemVer2))));
        assertEquals(pre.id(), version.stages().get(0).id());
        assertEquals("pre-drive", version.stages().get(0).code(),
                "rename never regenerates the code");
        assertEquals("Before driving", version.stages().get(0).nameEn());

        // 3. Publish fails while an included item is unstaged.
        platformTemplates.replaceStages(admin, created.id(), versionId, List.of(
                new TemplateStageRequest(pre.id(), "Before driving", null, null,
                        List.of(itemVer1)),
                new TemplateStageRequest(road.id(), "Road", null, null, List.of())));
        ApiException incomplete = assertThrows(ApiException.class,
                () -> platformTemplates.publish(admin, created.id(), versionId));
        assertEquals("TEMPLATE_STAGES_INCOMPLETE", incomplete.code());

        version = platformTemplates.replaceStages(admin, created.id(), versionId, List.of(
                new TemplateStageRequest(pre.id(), "Before driving", null, null,
                        List.of(itemVer1)),
                new TemplateStageRequest(road.id(), "Road", null, null,
                        List.of(itemVer2), "pre-drive")));
        assertEquals("pre-drive", version.stages().get(1).prerequisiteStageCode(),
                "TPL4-02 prerequisite round-trips through the save");
        platformTemplates.publish(admin, created.id(), versionId);

        // 4. A new draft copies the stage configuration, prerequisite included.
        var withDraft = platformTemplates.createDraft(admin, created.id());
        String draftId = withDraft.versions().get(0).id();
        var draftVersion = platformTemplates.version(created.id(), draftId);
        assertEquals(2, draftVersion.stages().size());
        assertEquals("pre-drive", draftVersion.stages().get(0).code());
        assertEquals("pre-drive", draftVersion.stages().get(1).prerequisiteStageCode());

        // 4b. Workshop clone copies stages; a draft save without stages keeps
        // them and an explicit list replaces them.
        CurrentUser wsAdmin = new CurrentUser(UUID.fromString(wsAdminId), "ws@test",
                "WORKSHOP_ADMIN", UUID.fromString(workshopId), null);
        TemplateDetailDto clone = workshopTemplates.cloneTemplate(
                wsAdmin, UUID.fromString(created.id()));
        createdTemplateIds.add(clone.id().toString());
        assertEquals(2, clone.draft().stages().size());
        assertEquals("pre-drive", clone.draft().stages().get(1).prerequisiteStageCode(),
                "TPL4-02 prerequisite copies with the clone");
        List<com.truereport.templates.api.TemplateCategoryRequest> cloneCategories =
                clone.draft().categories().stream()
                        .map(c -> new com.truereport.templates.api.TemplateCategoryRequest(
                                c.categoryId(), c.sortOrder(), c.included()))
                        .toList();
        List<com.truereport.templates.api.TemplateItemRequest> cloneItems =
                clone.draft().items().stream()
                        .map(i -> new com.truereport.templates.api.TemplateItemRequest(
                                i.masterItemVersionId(), i.sortOrder()))
                        .toList();

        TemplateDetailDto preserved = workshopTemplates.saveDraft(wsAdmin, clone.id(),
                new TemplateDraftRequest("Workshop staged " + uniqueCode, null, "FULL", null,
                        cloneCategories, cloneItems));
        assertEquals(2, preserved.draft().stages().size(),
                "a save without stages keeps the stored configuration");

        TemplateDetailDto replaced = workshopTemplates.saveDraft(wsAdmin, clone.id(),
                new TemplateDraftRequest("Workshop staged " + uniqueCode, null, "FULL", null,
                        cloneCategories, cloneItems,
                        List.of(new TemplateStageRequest(null, "Only stage", null, null,
                                List.of(itemVer1, itemVer2)))));
        assertEquals(1, replaced.draft().stages().size());
        assertEquals("only-stage", replaced.draft().stages().get(0).code());

        // 5. Technician checklist carries the ordered stage list and per-item
        //    fields, frozen at pin time.
        String cleanHex = UUID.randomUUID().toString().replace("-", "").replaceAll("[IOQ]", "X");
        String vin = ("9BWZZZ377" + cleanHex).substring(0, 17).toUpperCase();
        JobDto job = workshopJobs.create(wsAdmin, new CreateJobRequest(
                versionId, "QA Stage Customer", "+971500000021", "qa-stage@test.local",
                vin, "Toyota", "Camry", 2024, "PLT-77",
                1000, "KM", "AUTOMATIC", "PETROL", "en", null, null, true),
                "stg-job-" + uniqueCode);
        createdJobIds.add(job.id());
        workshopJobs.assign(wsAdmin, job.id(),
                new AssignTechnicianRequest(techId, "QA assign", job.version()));

        ChecklistDto checklist = technicianInspection.checklist(tech, job.id());
        assertEquals(2, checklist.stages().size());
        assertEquals("pre-drive", checklist.stages().get(0).code());
        assertEquals(List.of(checklist.items().get(0).itemCode()),
                checklist.stages().get(0).itemCodes());
        ChecklistItemDto first = checklist.items().get(0);
        assertEquals("pre-drive", first.stageCode());
        assertEquals("Before driving", first.stageName());
        assertEquals(0, first.stageOrder());
        assertEquals("road", checklist.items().get(1).stageCode());
        assertEquals(1, checklist.items().get(1).stageOrder());
        String hash = checklist.pinned().snapshotHash();

        // 6. Renaming the live stage does not rewrite the pin.
        jdbc.update("UPDATE platform_template_stages SET name_en = 'Renamed live' WHERE id = ?",
                pre.id());
        ChecklistDto again = technicianInspection.checklist(tech, job.id());
        assertEquals(hash, again.pinned().snapshotHash());
        assertEquals("Before driving", again.items().get(0).stageName(),
                "pinned stage names are immutable like labels");
        assertEquals(2, again.stages().size());
    }
}
