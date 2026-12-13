package com.truereport.templates;

import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.AssignTechnicianRequest;
import com.truereport.jobs.api.WorkshopJobDtos.AvailableTemplateDto;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.JobDto;
import com.truereport.localization.TranslationGate;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.templates.api.TemplateCategoryRequest;
import com.truereport.templates.api.TemplateDetailDto;
import com.truereport.templates.api.TemplateDraftRequest;
import com.truereport.templates.api.TemplateItemRequest;
import com.truereport.templates.api.TemplateSummaryDto;
import com.truereport.templates.config.PlatformTemplateDtos.CreateTemplateRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryDto;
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

import static org.junit.jupiter.api.Assertions.*;

/**
 * End-to-end integration test against the unified {@code platform_templates}
 * schema (V146):
 * - Platform templates start as DRAFT, follow maker-checker approval, and show up as ACTIVE
 * - Workshop admins can list Platform templates (read-only), clone them into WORKSHOP templates,
 *   customize categories & items, and publish directly (retiring prior published versions)
 * - Creating a job + opening the Technician checklist pins an immutable v2 snapshot so editing the
 *   template or item ordering afterwards does not raise CHECKLIST_SNAPSHOT_MISMATCH
 * - Retiring a template prevents creating new jobs from its version.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8",
        "DB_USER=truereport",
        "DB_PASSWORD=${DB_PASSWORD}",
        "JWT_SECRET=${JWT_SECRET}",
        "APP_ENCRYPTION_KEY=${APP_ENCRYPTION_KEY}",
        "APP_ENCRYPTION_KEY_PREVIOUS=${APP_ENCRYPTION_KEY_PREVIOUS:}",
        "APP_PII_KEYS=${APP_PII_KEYS:}",
        "APP_PII_ACTIVE_KEY_ID=${APP_PII_ACTIVE_KEY_ID:v1}",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.review.gate=off",
})
class UnifiedTemplateWorkflowIntegrationTest {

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
        List<String> residualJobs = jdbc.queryForList(
                "SELECT id FROM platform_jobs WHERE customer_email = 'qa@test.local'",
                String.class);
        for (String r : residualJobs) {
            if (!createdJobIds.contains(r)) {
                createdJobIds.add(r);
            }
        }
        List<String> residualTemplates = jdbc.queryForList(
                "SELECT id FROM platform_templates WHERE code LIKE 'UTPL-%' OR name LIKE 'QA Platform Unified%'",
                String.class);
        for (String t : residualTemplates) {
            if (!createdTemplateIds.contains(t)) {
                createdTemplateIds.add(t);
            }
        }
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
                jdbc.update("DELETE FROM platform_change_requests WHERE entity_type = 'TEMPLATE_VERSION' AND entity_id = ?", verId);
                jdbc.update("DELETE FROM platform_template_items WHERE template_version_id = ?", verId);
                jdbc.update("DELETE FROM platform_template_categories WHERE template_version_id = ?", verId);
            }
            jdbc.update("UPDATE platform_templates SET current_published_version_id = NULL WHERE id = ?", templateId);
            jdbc.update("DELETE FROM platform_template_versions WHERE template_id = ?", templateId);
            jdbc.update("DELETE FROM content_translation WHERE entity_type = 'TEMPLATE' AND entity_id = ?", templateId);
            jdbc.update("DELETE FROM platform_templates WHERE id = ?", templateId);
        }
    }

    @Test
    void unifiedPlatformCloneWorkshopDirectPublishAndImmutableSnapshot() {
        List<Map<String, Object>> seededItems = jdbc.queryForList("""
                SELECT piv.id AS item_version_id, pi.category_id AS category_id
                FROM platform_item_versions piv
                JOIN platform_items pi ON pi.id = piv.item_id
                WHERE piv.status = 'PUBLISHED' AND pi.status = 'PUBLISHED'
                ORDER BY pi.category_id, pi.stable_code
                LIMIT 2
                """);
        assertFalse(seededItems.isEmpty(), "At least one published master item must exist");
        String itemVer1 = seededItems.get(0).get("item_version_id").toString();
        String cat1 = seededItems.get(0).get("category_id").toString();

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
        assertNotNull(workshopId, "Seeded active workshop must exist");
        if (wsAdminId == null) {
            wsAdminId = UUID.randomUUID().toString();
        }
        if (techId == null) {
            // Find any active workshop that has a technician.
            for (Map<String, Object> row : memberships) {
                if ("TECHNICIAN".equals(row.get("role").toString())) {
                    workshopId = row.get("workshop_id").toString();
                    techId = row.get("user_id").toString();
                    break;
                }
            }
        }
        assertNotNull(techId, "Seeded active technician must exist");

        CurrentUser maker = new CurrentUser(UUID.randomUUID(), "maker@test", "PLATFORM_ADMIN", null, null);
        CurrentUser checker = new CurrentUser(UUID.randomUUID(), "checker@test", "PLATFORM_ADMIN", null, null);
        CurrentUser wsAdmin = new CurrentUser(UUID.fromString(wsAdminId), "ws@test", "WORKSHOP_ADMIN", UUID.fromString(workshopId), null);
        CurrentUser tech = new CurrentUser(UUID.fromString(techId), "tech@test", "TECHNICIAN", UUID.fromString(workshopId), null);

        // 1. Platform Admin creates a template -> starts in DRAFT on v1.
        String uniqueCode = "UTPL-" + UUID.randomUUID().toString().substring(0, 8);
        var platformCreated = platformTemplates.create(maker, new CreateTemplateRequest(
                uniqueCode, "QA Platform Unified", "QA desc",
                Map.of("name", Map.of("ar", "قالب موحد"), "description", Map.of("ar", "وصف"))));
        createdTemplateIds.add(platformCreated.id());
        assertEquals("DRAFT", platformCreated.status());
        String pVersion1 = platformCreated.versions().get(0).id();

        // Approve translation overlays for any active extended languages so maker-checker gate passes cleanly.
        for (String lang : translationGate.liveExtendedLanguages()) {
            for (String field : List.of("name", "description")) {
                jdbc.update("""
                        INSERT INTO content_translation
                            (id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at)
                        VALUES (?, 'TEMPLATE', ?, ?, ?, 'Localized QA', 'AUTHORED', 'REVIEWED', 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                        ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Localized QA', updated_at = CURRENT_TIMESTAMP
                        """, UUID.randomUUID().toString(), platformCreated.id(), field, lang);
            }
        }

        // Replace categories first, then items -> categories remain intact.
        platformTemplates.replaceCategories(maker, platformCreated.id(), pVersion1,
                List.of(new com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest(
                        cat1, true, 0)));
        TemplateVersionDto updatedVer = platformTemplates.replaceItems(maker, platformCreated.id(), pVersion1,
                List.of(new com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest(
                        cat1, itemVer1, true, 0)));
        List<TemplateCategoryDto> includedCats = updatedVer.categories().stream()
                .filter(TemplateCategoryDto::included).toList();
        assertFalse(includedCats.isEmpty());

        // Maker-checker publish -> approve.
        platformTemplates.publish(maker, platformCreated.id(), pVersion1);
        ApiException selfApprove = assertThrows(ApiException.class,
                () -> platformTemplates.approve(maker, platformCreated.id(), pVersion1));
        assertEquals("MAKER_CHECKER_SELF_APPROVAL", selfApprove.code());

        var platformApproved = platformTemplates.approve(checker, platformCreated.id(), pVersion1);
        assertEquals("ACTIVE", platformApproved.status());
        assertEquals(pVersion1, platformApproved.currentPublishedVersionId());

        // 2. Workshop Admin lists with includePlatform=true, cannot mutate Platform template directly,
        //    clones into WORKSHOP template, customizes, and directly publishes v1 + v2 (retiring v1).
        List<TemplateSummaryDto> visibleToWorkshop = workshopTemplates.list(wsAdmin, true);
        TemplateSummaryDto platformEntry = visibleToWorkshop.stream()
                .filter(t -> t.id().toString().equals(platformCreated.id()))
                .findFirst()
                .orElseThrow();
        assertEquals("PLATFORM", platformEntry.scope());
        assertEquals("PUBLISHED", platformEntry.status());

        assertThrows(ApiException.class, () -> workshopTemplates.saveDraft(
                wsAdmin, UUID.fromString(platformCreated.id()),
                new TemplateDraftRequest("Hack", null, "FULL", "CAR", List.of(), List.of())));

        TemplateDetailDto cloned = workshopTemplates.cloneTemplate(
                wsAdmin, UUID.fromString(platformCreated.id()));
        createdTemplateIds.add(cloned.id().toString());
        assertEquals("WORKSHOP", cloned.scope());
        assertEquals("DRAFT", cloned.status());
        assertNotNull(cloned.draft());
        assertEquals(1, cloned.draft().items().size());

        TemplateDetailDto savedDraft = workshopTemplates.saveDraft(wsAdmin, cloned.id(),
                new TemplateDraftRequest(
                        "Workshop Custom Clone " + uniqueCode,
                        "Workshop description",
                        "PRE_PURCHASE",
                        "SUV",
                        List.of(new TemplateCategoryRequest(UUID.fromString(cat1), 0, true)),
                        List.of(new TemplateItemRequest(UUID.fromString(itemVer1), 0))));
        assertNotNull(savedDraft.draft());
        assertEquals(1, savedDraft.draft().categories().size());

        TemplateDetailDto pubV1 = workshopTemplates.publish(wsAdmin, cloned.id());
        assertEquals("PUBLISHED", pubV1.status());
        assertNull(pubV1.draft());
        UUID v1Id = pubV1.currentPublishedVersionId();
        assertNotNull(v1Id);

        // Publish v2 directly and verify v1 becomes RETIRED automatically.
        workshopTemplates.createDraft(wsAdmin, cloned.id());
        TemplateDetailDto pubV2 = workshopTemplates.publish(wsAdmin, cloned.id());
        UUID v2Id = pubV2.currentPublishedVersionId();
        assertNotNull(v2Id);
        assertNotEquals(v1Id, v2Id);
        String v1Status = jdbc.queryForObject(
                "SELECT status FROM platform_template_versions WHERE id = ?",
                String.class, v1Id.toString());
        assertEquals("RETIRED", v1Status);

        // Verify available templates in Job Wizard includes Workshop template with WORKSHOP scope.
        List<AvailableTemplateDto> available = workshopJobs.availableTemplates(wsAdmin);
        assertTrue(available.stream().anyMatch(a ->
                a.templateId().equals(cloned.id().toString()) && "WORKSHOP".equals(a.scope())));

        // 3. Create job on workshop v2 -> assign to technician -> open checklist -> verify immutable v2 snapshot.
        String cleanHex = UUID.randomUUID().toString().replace("-", "").replaceAll("[IOQ]", "X");
        String vin1 = ("9BWZZZ377" + cleanHex).substring(0, 17).toUpperCase();
        String vin2 = ("9BWZZZ378" + cleanHex).substring(0, 17).toUpperCase();
        JobDto createdJob = workshopJobs.create(wsAdmin, new CreateJobRequest(
                v2Id.toString(), "QA Customer", "+971500000011", "qa@test.local",
                vin1, "Toyota", "Camry", 2024, "PLT-99",
                12000, "KM", "AUTOMATIC", "PETROL", "en", null, null, true), "utpl-job-" + uniqueCode);
        createdJobIds.add(createdJob.id());
        workshopJobs.assign(wsAdmin, createdJob.id(),
                new AssignTechnicianRequest(techId, "QA assign", createdJob.version()));

        ChecklistDto checklist1 = technicianInspection.checklist(tech, createdJob.id());
        assertEquals(1, checklist1.items().size());
        String snapJson = jdbc.queryForObject(
                "SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                String.class, createdJob.id());
        assertNotNull(snapJson);
        assertTrue(snapJson.contains("\"schemaVersion\":2"));

        // Mutate item sort order in live template table; opening checklist again keeps pinned snapshot!
        jdbc.update("UPDATE platform_template_items SET sort_order = 99 WHERE template_version_id = ?", v2Id.toString());
        ChecklistDto checklist2 = technicianInspection.checklist(tech, createdJob.id());
        assertEquals(0, checklist2.items().get(0).sortOrder());
        assertEquals(checklist1.pinned().snapshotHash(), checklist2.pinned().snapshotHash());

        // 4. Retiring workshop template blocks creating new jobs against its previously published version.
        workshopTemplates.retire(wsAdmin, cloned.id());
        assertThrows(ApiException.class, () -> workshopJobs.create(wsAdmin, new CreateJobRequest(
                v2Id.toString(), "QA Customer 2", "+971500000012", null,
                vin2, "Honda", "Civic", 2024, "PLT-100",
                100, "KM", "AUTOMATIC", "PETROL", "en", null, null, true), "utpl-job-2-" + uniqueCode));
    }
}
