package com.truereport.reports;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.jobs.PlatformJobStore.ReportVersionRow;
import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.AssignTechnicianRequest;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.JobDto;
import com.truereport.localization.TranslationGate;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.TechnicianStore;
import com.truereport.technician.api.TechnicianDtos.AssignmentDecisionRequest;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistItemDto;
import com.truereport.technician.api.TechnicianDtos.CompleteRequest;
import com.truereport.technician.api.TechnicianDtos.EvidenceRuleDto;
import com.truereport.technician.api.TechnicianDtos.SignatureRequest;
import com.truereport.templates.TemplateStageRequest;
import com.truereport.templates.config.PlatformTemplateDtos.CreateTemplateRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import com.truereport.templates.config.PlatformTemplateService;
import com.truereport.tenancy.BrandResolver;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;
import org.thymeleaf.context.Context;
import org.thymeleaf.spring6.SpringTemplateEngine;
import org.thymeleaf.templateresolver.FileTemplateResolver;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL6-01: report integration fixtures for staged templates.
 *
 * <p>A job whose published template has two stages (with a prerequisite) runs
 * through the real chain - pin, assessments (one stage entry blocked with a
 * recorded reason), submission, approval - and the stored report snapshot must
 * carry the stage grouping with:
 * <ul>
 *   <li>stage names, order, prerequisite and item membership taken from the
 *       pinned checklist, not the live template (the live rows are edited
 *       between the pin and the approval),</li>
 *   <li>a blocked entry kept as blocked with its recorded reason - never
 *       rewritten into a pass,</li>
 *   <li>counts per stage (items, blocked) derived from the frozen results, and
 *       a post-approval template edit that leaves the report unchanged.</li>
 * </ul>
 * The report PDF harness then renders the stage section for all four report
 * languages (en/ar/es/fr); Arabic is asserted RTL with the pinned Arabic stage
 * name. The harness captures print HTML (no Chromium, no PDF golden files).
 *
 * <p>R1-01 (Reports initiative: single primary generation) is implemented here:
 * N active document types still produce exactly ONE primary document row per
 * report version snapshot, and that row keeps the PRIMARY type/code.
 *
 * <p>Every row is rolled back with the test transaction; storage files written
 * by the signature/evidence paths are deleted afterwards.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.review.gate=off",
        "truereport.templates.stages.enabled=true",
        // The shared test database carries more accumulated usage than any plan
        // allowance; the meter is not what this pack verifies.
        "truereport.billing.enforcement.enabled=false",
})
@Transactional
class StagedReportIntegrationTest {

    private static final String RUN =
            UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final AtomicInteger SEQ = new AtomicInteger();

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private PlatformTemplateService platformTemplates;
    @Autowired
    private WorkshopJobAdminService workshopJobs;
    @Autowired
    private TechnicianInspectionService technicianInspection;
    @Autowired
    private TechnicianStore technicianStore;
    @Autowired
    private PlatformJobStore jobStore;
    @Autowired
    private com.truereport.jobs.PlatformJobDocumentService documents;
    @Autowired
    private io.micrometer.core.instrument.MeterRegistry meters;
    @Autowired
    private TranslationGate translationGate;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private ReportViewMapper viewMapper;
    @Autowired
    private ReportFonts reportFonts;
    @Autowired
    private BrandResolver brands;
    @Autowired
    private ObjectStorage storage;

    private final List<String> storageKeys = new ArrayList<>();

    @AfterEach
    void deleteStorageFiles() {
        for (String key : storageKeys) {
            try {
                storage.delete(key);
            } catch (RuntimeException ignored) {
                // Best effort: the database rows are rolled back either way.
            }
        }
    }

    // ------------------------------------------------------------ fixtures

    private record Seeded(String templateId, String versionId, String item1VersionId,
                          String item2VersionId) {
    }

    private record Branch(String workshopId, String orgId, String techId) {
    }

    private CurrentUser platformAdmin() {
        return new CurrentUser(UUID.randomUUID(), "tpl6@test", "PLATFORM_ADMIN", null, null);
    }

    private CurrentUser workshopAdmin(Branch branch) {
        return new CurrentUser(UUID.randomUUID(), "ws.admin@test", "WORKSHOP_ADMIN",
                UUID.fromString(branch.workshopId()), null);
    }

    private CurrentUser technician(Branch branch) {
        return new CurrentUser(UUID.fromString(branch.techId()), "tech@test", "TECHNICIAN",
                UUID.fromString(branch.workshopId()), null, UUID.fromString(branch.orgId()),
                "WORKSHOP", null, java.util.Set.of(UUID.fromString(branch.workshopId())));
    }

    /** One real seeded branch with an active technician and its organisation. */
    private Branch branch() {
        Map<String, Object> row = jdbc.queryForMap("""
                SELECT LOWER(BIN_TO_UUID(m.workshop_id)) AS workshop_id,
                       LOWER(BIN_TO_UUID(w.organisation_id)) AS org_id,
                       LOWER(BIN_TO_UUID(m.user_id)) AS user_id
                FROM workshop_memberships m
                JOIN workshops w ON w.id = m.workshop_id
                WHERE w.status = 'ACTIVE' AND m.status = 'ACTIVE'
                  AND m.member_role = 'TECHNICIAN'
                ORDER BY m.workshop_id, m.user_id
                LIMIT 1
                """);
        return new Branch(row.get("workshop_id").toString(), row.get("org_id").toString(),
                row.get("user_id").toString());
    }

    /** Creates and publishes a staged template with two real master items. */
    private Seeded seedPublishedStagedTemplate() {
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

        CurrentUser admin = platformAdmin();
        String code = "T6-" + RUN + "-" + SEQ.incrementAndGet();
        var created = platformTemplates.create(admin, new CreateTemplateRequest(
                code, "QA TPL6 Template " + code, "QA TPL6", Map.of()));
        String versionId = created.versions().get(0).id();
        for (String lang : translationGate.liveExtendedLanguages()) {
            for (String field : List.of("name", "description")) {
                jdbc.update("""
                        INSERT INTO content_translation
                            (id, entity_type, entity_id, field_name, lang, body, origin, status,
                             source_lang, created_at, updated_at)
                        VALUES (?, 'TEMPLATE', ?, ?, ?, 'Localized QA', 'AUTHORED', 'REVIEWED',
                                'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                        ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Localized QA',
                                                updated_at = CURRENT_TIMESTAMP
                        """, UUID.randomUUID().toString(), created.id(), field, lang);
            }
        }
        platformTemplates.replaceCategories(admin, created.id(), versionId, List.of(
                new TemplateCategoryRequest(cat1, true, 0),
                new TemplateCategoryRequest(cat2, true, 1)));
        platformTemplates.replaceItems(admin, created.id(), versionId, List.of(
                new TemplateItemRequest(cat1, itemVer1, true, 0),
                new TemplateItemRequest(cat2, itemVer2, true, 1)));
        platformTemplates.replaceStages(admin, created.id(), versionId, List.of(
                new TemplateStageRequest(null, "Pre-drive", "قبل القيادة", null,
                        List.of(itemVer1)),
                new TemplateStageRequest(null, "Road", "الطريق", null, List.of(itemVer2),
                        "pre-drive")));
        platformTemplates.publish(admin, created.id(), versionId);
        return new Seeded(created.id(), versionId, itemVer1, itemVer2);
    }

    private CreateJobRequest jobRequest(String versionId) {
        String cleanHex = UUID.randomUUID().toString().replace("-", "").replaceAll("[IOQ]", "X");
        String vin = ("9BWZZZ377" + cleanHex).substring(0, 17).toUpperCase();
        return new CreateJobRequest(versionId, "QA TPL6 Customer", "+971500000041",
                "qa-tpl6@test.local", vin, "Toyota", "Camry", 2024, "PLT-61",
                1000, "KM", "AUTOMATIC", "PETROL", "en", null, null, true);
    }

    /** Creates a job, assigns the seeded technician and accepts the assignment. */
    private String createAcceptedJob(Branch branch, String versionId) {
        JobDto job = workshopJobs.create(workshopAdmin(branch), jobRequest(versionId),
                "tpl6-job-" + UUID.randomUUID());
        workshopJobs.assign(workshopAdmin(branch), job.id(),
                new AssignTechnicianRequest(branch.techId(), "QA assign", job.version()));
        technicianInspection.decideAssignment(technician(branch), job.id(),
                new AssignmentDecisionRequest(
                        technicianInspection.job(technician(branch), job.id()).version(), null),
                true);
        return job.id();
    }

    private ChecklistItemDto itemOfStage(ChecklistDto checklist, String stageCode) {
        return checklist.items().stream()
                .filter(item -> stageCode.equals(item.stageCode()))
                .findFirst().orElseThrow();
    }

    private void insertAssessment(String jobId, ChecklistItemDto item, String resultCode,
                                  String reasonCode, Integer score) {
        String assessmentId = technicianStore.insertAssessment(
                jobId, item.itemVersionId(), item.itemCode(), resultCode, null,
                resultCode, score, score, null, null, reasonCode, null, 1L,
                UUID.randomUUID().toString());
        assertTrue(assessmentId != null);
    }

    /** One photo and one video per item, meeting the pinned evidence rules. */
    private void insertEvidence(ChecklistDto checklist, String jobId) {
        for (ChecklistItemDto item : checklist.items()) {
            String resultCode = jdbc.queryForObject(
                    "SELECT result_code FROM platform_assessments WHERE job_id = ? AND item_code = ?",
                    String.class, jobId, item.itemCode());
            int photos = 1;
            int videos = 1;
            for (EvidenceRuleDto rule : item.evidenceRules()) {
                if (resultCode.equals(rule.resultCode())) {
                    photos = Math.max(photos, rule.minPhotos());
                    videos = Math.max(videos, rule.minVideos());
                }
            }
            insertEvidenceRows(jobId, item, "PHOTO", photos);
            insertEvidenceRows(jobId, item, "VIDEO", videos);
        }
    }

    private void insertEvidenceRows(String jobId, ChecklistItemDto item, String type, int count) {
        for (int i = 0; i < count; i++) {
            String id = UUID.randomUUID().toString();
            String key = "test/tpl6/" + id;
            String mime = "PHOTO".equals(type) ? "image/jpeg" : "video/mp4";
            byte[] content = "tpl6-fixture".getBytes(StandardCharsets.UTF_8);
            storage.put(key, content, mime);
            storageKeys.add(key);
            technicianStore.insertEvidence(id, jobId, item.itemVersionId(), item.itemCode(),
                    null, type, key, mime, content.length, "a".repeat(64),
                    LocalDateTime.now(), "CAMERA", null,
                    "PHOTO".equals(type) ? 640 : null, "PHOTO".equals(type) ? 480 : null,
                    "VIDEO".equals(type) ? 6000L : null, null, null,
                    UUID.randomUUID().toString());
            technicianStore.completeEvidence(id, null, null, null);
        }
    }

    private void sign(Branch branch, String jobId) {
        try {
            var image = new java.awt.image.BufferedImage(
                    240, 80, java.awt.image.BufferedImage.TYPE_INT_RGB);
            var graphics = image.createGraphics();
            graphics.setColor(java.awt.Color.WHITE);
            graphics.fillRect(0, 0, 240, 80);
            graphics.setColor(java.awt.Color.BLACK);
            graphics.drawString("Customer signature", 20, 40);
            graphics.dispose();
            var output = new ByteArrayOutputStream();
            javax.imageio.ImageIO.write(image, "png", output);
            technicianInspection.signature(technician(branch), jobId,
                    new SignatureRequest("Customer Owner", "test-device", "DRAWN",
                            java.util.Base64.getEncoder().encodeToString(output.toByteArray()),
                            "image/png"));
            technicianStore.signature(jobId)
                    .ifPresent(row -> storageKeys.add(row.storageKey()));
        } catch (java.io.IOException exception) {
            throw new IllegalStateException(exception);
        }
    }

    // -------------------------------------------------------------- test

    @Test
    void stagedBlockedReportUsesThePinAndRendersTheStageSectionInEveryLanguage()
            throws Exception {
        Seeded seeded = seedPublishedStagedTemplate();
        Branch branch = branch();
        String jobId = createAcceptedJob(branch, seeded.versionId());

        ChecklistDto checklist = technicianInspection.checklist(technician(branch), jobId);
        assertEquals(2, checklist.stages().size(), "both stages are served from the pin");
        ChecklistItemDto preItem = itemOfStage(checklist, "pre-drive");
        ChecklistItemDto roadItem = itemOfStage(checklist, "road");

        insertAssessment(jobId, preItem, "NO_ISSUE_OBSERVED", null, 100);
        insertAssessment(jobId, roadItem, "COULD_NOT_VERIFY", "VEHICLE_UNSAFE", null);
        insertEvidence(checklist, jobId);
        sign(branch, jobId);

        // The live stage rows change AFTER the pin and BEFORE the approval:
        // renamed, prerequisite removed and the road item moved to pre-drive.
        String preStageId = jdbc.queryForObject("""
                SELECT id FROM platform_template_stages
                WHERE template_version_id = ? AND code = 'pre-drive'
                """, String.class, seeded.versionId());
        jdbc.update("""
                UPDATE platform_template_stages
                SET name_en = 'MUTATED stage', prerequisite_stage_code = NULL
                WHERE template_version_id = ? AND code = 'road'
                """, seeded.versionId());
        jdbc.update("""
                UPDATE platform_template_item_stages mis
                JOIN platform_template_items ti ON ti.id = mis.template_item_id
                SET mis.stage_id = ?
                WHERE ti.template_version_id = ? AND ti.item_version_id = ?
                """, preStageId, seeded.versionId(), seeded.item2VersionId());
        assertEquals("MUTATED stage", jdbc.queryForObject("""
                SELECT name_en FROM platform_template_stages
                WHERE template_version_id = ? AND code = 'road'
                """, String.class, seeded.versionId()), "the live row really changed");
        assertEquals(0, jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_template_item_stages mis
                JOIN platform_template_items ti ON ti.id = mis.template_item_id
                JOIN platform_template_stages s ON s.id = mis.stage_id
                WHERE ti.template_version_id = ? AND ti.item_version_id = ? AND s.code = 'road'
                """, Integer.class, seeded.versionId(), seeded.item2VersionId()),
                "the live assignment really changed");

        technicianInspection.complete(technician(branch), jobId, new CompleteRequest(null), null);
        JobRow row = jobStore.findJob(branch.workshopId(), jobId).orElseThrow();
        workshopJobs.approve(workshopAdmin(branch), jobId,
                new ApproveJobRequest(null, null, row.version()), null);

        ReportVersionRow version = jobStore.latestReportVersion(jobId).orElseThrow();
        JsonNode snapshot = objectMapper.readTree(version.snapshotJson());
        JsonNode stages = snapshot.path("stages");
        assertEquals(2, stages.size(), "both pinned stages are in the report snapshot");
        assertEquals("pre-drive", stages.get(0).path("code").asText());
        assertEquals("road", stages.get(1).path("code").asText());
        assertEquals("Pre-drive", stages.get(0).path("nameEn").asText(),
                "the pinned name, not the mutated live row");
        assertEquals("Road", stages.get(1).path("nameEn").asText());
        assertEquals("قبل القيادة", stages.get(0).path("nameAr").asText());
        assertEquals("pre-drive", stages.get(1).path("prerequisiteStageCode").asText(),
                "the pinned prerequisite, not the cleared live row");
        assertEquals(1, stages.get(0).path("items").size(), "one item per stage");
        assertEquals(1, stages.get(1).path("items").size());

        JsonNode blockedItem = stages.get(1).path("items").get(0);
        assertEquals(roadItem.itemCode(), blockedItem.path("stableCode").asText());
        assertEquals("COULD_NOT_VERIFY", blockedItem.path("resultCode").asText(),
                "blocked stays blocked");
        assertNotEquals("NO_ISSUE_OBSERVED", blockedItem.path("resultCode").asText(),
                "a blocked entry is never rewritten into a pass");
        assertEquals("VEHICLE_UNSAFE", blockedItem.path("reasonCode").asText(),
                "the recorded reason travels with the report");
        assertEquals("NO_ISSUE_OBSERVED",
                stages.get(0).path("items").get(0).path("resultCode").asText());

        // A later template edit cannot change the stored report.
        jdbc.update("""
                UPDATE platform_template_stages SET name_en = 'MUTATED again'
                WHERE template_version_id = ? AND code = 'road'
                """, seeded.versionId());
        assertEquals(version.snapshotJson(),
                jobStore.latestReportVersion(jobId).orElseThrow().snapshotJson(),
                "the stored report snapshot is unchanged by a live template edit");

        // R1-01: one primary document per snapshot - the per-type loop is gone,
        // and the row keeps the PRIMARY type/code for storage compatibility.
        row = jobStore.findJob(branch.workshopId(), jobId).orElseThrow();
        int activeTypes = jobStore.activeDocumentTypes().size();
        String primaryCode = jobStore.activeDocumentTypes().getFirst().code();
        assertTrue(activeTypes >= 2, "the platform document type set is multi-type");
        double readyBefore =
                meters.counter("truereport.report.generation", "status", "ready").count();
        documents.generateForVersion(row, version.id());
        var generated = jobStore.documents(version.id());
        assertEquals(1, generated.size(),
                "exactly one primary document per report version snapshot");
        assertEquals(primaryCode, generated.getFirst().documentTypeCode(),
                "the PRIMARY type/code is preserved on the row");
        assertEquals("READY", generated.getFirst().status(),
                String.valueOf(generated.getFirst().error()));
        storageKeys.add(generated.getFirst().storageKey());
        assertEquals(readyBefore + 1,
                meters.counter("truereport.report.generation", "status", "ready").count(),
                0.0, "one generation per snapshot, no per-type loop");
        assertEquals(1, workshopJobs.documents(workshopAdmin(branch), jobId).size(),
                "the documents list keeps its shape with the one primary row");

        for (String language : List.of("en", "ar", "es", "fr")) {
            Map<String, Object> page = printPage(version, language);
            List<Map<String, Object>> stageModels = stageModels(page);
            assertEquals(2, stageModels.size());
            // Stage names are content: Arabic serves nameAr, every other report
            // language serves nameEn (the only names the template pin freezes).
            boolean arabic = "ar".equals(language);
            assertEquals(arabic ? "قبل القيادة" : "Pre-drive", stageModels.get(0).get("name"));
            assertEquals(arabic ? "الطريق" : "Road", stageModels.get(1).get("name"));
            assertEquals(1, stageModels.get(0).get("totalCount"));
            assertEquals(0, stageModels.get(0).get("blockedCount"));
            assertEquals(1, stageModels.get(1).get("totalCount"));
            assertEquals(1, stageModels.get(1).get("blockedCount"));
            assertEquals(true, stageModels.get(1).get("blocked"));
            assertEquals(ReportMessages.label(language, "stageBlocked"),
                    stageModels.get(1).get("statusLabel"));
            Map<String, Object> stageItem =
                    firstItem(stageModels.get(1));
            assertEquals(true, stageItem.get("blocked"));
            assertNotEquals("PASS", stageItem.get("passFailStatus"),
                    language + ": a blocked entry never carries the pass label");
            assertEquals("VEHICLE_UNSAFE", stageItem.get("blockedReason"));

            String html = render(page);
            assertTrue(html.contains(escaped(ReportMessages.label(language, "stages"))),
                    language + ": stage heading rendered");
            assertTrue(html.contains(escaped(ReportMessages.label(language, "stageBlocked"))),
                    language + ": blocked badge rendered");
            assertTrue(html.contains(escaped(ReportMessages.label(language, "blocked"))),
                    language + ": blocked label rendered");
            assertTrue(html.contains("VEHICLE_UNSAFE"), language + ": reason rendered");
            assertTrue(html.contains("stage-blocked-row"), language + ": blocked row class");
            if (arabic) {
                assertTrue(html.contains("dir=\"rtl\""), "Arabic report is RTL");
                assertTrue(html.contains("قبل القيادة"), "pinned Arabic stage name");
            } else {
                assertTrue(html.contains("dir=\"ltr\""), language + " report is LTR");
                assertTrue(html.contains("Pre-drive"), language + ": pinned stage name");
            }
        }
    }

    // ------------------------------------------------------------- render

    private Map<String, Object> printPage(ReportVersionRow row, String language)
            throws Exception {
        ObjectNode root = (ObjectNode) objectMapper.readTree(row.snapshotJson());
        root.put("language", language);
        String json = objectMapper.writeValueAsString(root);
        ReportVersion version = new ReportVersion(UUID.randomUUID(), UUID.randomUUID(),
                row.versionNo(), "STAGED-REPORT-" + RUN, new byte[]{1}, json, new byte[]{2},
                LocalDateTime.now());
        Map<String, Object> page = viewMapper.printPage(version, List.of());
        page.put("brand", brands.forWorkshop(version.getWorkshopId()).templateModel());
        page.put("fontCss", reportFonts.fontCss());
        return page;
    }

    private String render(Map<String, Object> page) {
        Context context = new Context();
        context.setVariable("r", page);
        return engine().process("report/print-report", context);
    }

    private SpringTemplateEngine engine() {
        FileTemplateResolver resolver = new FileTemplateResolver();
        resolver.setPrefix("src/main/resources/templates/");
        resolver.setSuffix(".html");
        resolver.setCharacterEncoding(StandardCharsets.UTF_8.name());
        resolver.setTemplateMode("HTML");
        SpringTemplateEngine engine = new SpringTemplateEngine();
        engine.setTemplateResolver(resolver);
        return engine;
    }

    /** Thymeleaf HTML-escapes th:text output (e.g. the French apostrophe). */
    private static String escaped(String text) {
        return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
                .replace("\"", "&quot;").replace("'", "&#39;");
    }

    @SuppressWarnings("unchecked")
    private List<Map<String, Object>> stageModels(Map<String, Object> page) {
        return (List<Map<String, Object>>) page.get("stages");
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> firstItem(Map<String, Object> stage) {
        return ((List<Map<String, Object>>) stage.get("items")).get(0);
    }
}
