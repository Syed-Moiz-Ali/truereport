package com.truereport.jobs;

import com.truereport.jobs.api.WorkshopJobDtos.AssignTechnicianRequest;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.JobDto;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.config.OptionSetRepository;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.api.TechnicianDtos.AssessmentDto;
import com.truereport.technician.api.TechnicianDtos.AssessmentRequest;
import com.truereport.technician.api.TechnicianDtos.AssignmentDecisionRequest;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistItemDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistStageDto;
import com.truereport.technician.api.TechnicianDtos.EvidenceRuleDto;
import com.truereport.technician.api.TechnicianDtos.IssueFieldDto;
import com.truereport.technician.api.TechnicianDtos.IssueValueDto;
import com.truereport.technician.api.TechnicianDtos.MeasurementBandDto;
import com.truereport.technician.api.TechnicianDtos.OptionDto;
import com.truereport.technician.api.TechnicianDtos.ScoreBandDto;
import com.truereport.technician.api.TechnicianDtos.SelfServiceTemplateDto;
import com.truereport.technician.api.TechnicianDtos.SummaryDto;
import com.truereport.templates.TemplateStageRequest;
import com.truereport.templates.config.PlatformTemplateDtos.CreateTemplateRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import com.truereport.templates.config.PlatformTemplateService;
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
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL5-01: job/technician integration with the template chain, consuming the
 * existing building blocks instead of rebuilding them.
 *
 * <ul>
 *   <li>job creation pins the published template version on the job row
 *       ({@code template_version_id}, TPL2-01 availability gate);</li>
 *   <li>the technician checklist pin freezes every served template field -
 *       labels, result options, options, score/measurement bands, evidence
 *       rules, field roles, reason codes and stages - so editing the live
 *       template, item, option or stage afterwards leaves the stored snapshot
 *       JSON, its hash and the served values byte-identical;</li>
 *   <li>stage prerequisite/blocked rules (TPL4-02) run on the pinned stages,
 *       not the live rows;</li>
 *   <li>the self-service list (JC-03) serves only published, opted-in
 *       versions of the single availability rule;</li>
 *   <li>a cross-tenant template id is a neutral 404 on the pin path.</li>
 * </ul>
 *
 * <p>M1-12 (pin at job creation, hash-checked sync mutations, translations in
 * the pin) is implemented by {@code JobSnapshotPinService}; this pack verifies
 * the template-field freeze and the availability rule, and the M1-12-specific
 * guarantees live in {@code SnapshotPinGuaranteesIntegrationTest}. Every
 * mutation runs inside the rolled-back test transaction.</p>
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
class TechnicianTemplatePinIntegrationTest {

    private static final String RUN =
            UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String FIELD_CODE = "T5F" + RUN;
    private static final String ACTOR = UUID.randomUUID().toString();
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
    private PlatformJobStore jobStore;
    @Autowired
    private OptionSetRepository optionSets;
    @Autowired
    private TranslationGate translationGate;

    // ------------------------------------------------------------ fixtures

    private record Seeded(String templateId, String versionId, String item1VersionId,
                          String item2VersionId, String item1Code, String item2Code) {
    }

    private record Branch(String workshopId, String orgId, String techId) {
    }

    private CurrentUser platformAdmin() {
        return new CurrentUser(UUID.randomUUID(), "tpl5@test", "PLATFORM_ADMIN", null, null);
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

    /** Creates and publishes a template with two real master items (optionally staged). */
    private Seeded seedPublishedTemplate(boolean withStages) {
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
        String code = "T5-" + RUN + "-" + SEQ.incrementAndGet();
        var created = platformTemplates.create(admin, new CreateTemplateRequest(
                code, "QA TPL5 Template " + code, "QA TPL5", Map.of()));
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
        if (withStages) {
            platformTemplates.replaceStages(admin, created.id(), versionId, List.of(
                    new TemplateStageRequest(null, "Pre-drive", "قبل القيادة", null,
                            List.of(itemVer1)),
                    new TemplateStageRequest(null, "Road", null, null, List.of(itemVer2),
                            "pre-drive")));
        }
        platformTemplates.publish(admin, created.id(), versionId);
        return new Seeded(created.id(), versionId, itemVer1, itemVer2,
                itemCode(itemVer1), itemCode(itemVer2));
    }

    private String itemCode(String itemVersionId) {
        return jdbc.queryForObject("""
                SELECT i.stable_code FROM platform_item_versions v
                JOIN platform_items i ON i.id = v.item_id WHERE v.id = ?
                """, String.class, itemVersionId);
    }

    private CreateJobRequest jobRequest(String versionId) {
        String cleanHex = UUID.randomUUID().toString().replace("-", "").replaceAll("[IOQ]", "X");
        String vin = ("9BWZZZ377" + cleanHex).substring(0, 17).toUpperCase();
        return new CreateJobRequest(versionId, "QA TPL5 Customer", "+971500000031",
                "qa-tpl5@test.local", vin, "Toyota", "Camry", 2024, "PLT-51",
                1000, "KM", "AUTOMATIC", "PETROL", "en", null, null, true);
    }

    /** Creates a job, assigns the seeded technician and accepts the assignment. */
    private String createAcceptedJob(Branch branch, String versionId) {
        JobDto job = workshopJobs.create(workshopAdmin(branch), jobRequest(versionId),
                "tpl5-job-" + UUID.randomUUID());
        workshopJobs.assign(workshopAdmin(branch), job.id(),
                new AssignTechnicianRequest(branch.techId(), "QA assign", job.version()));
        technicianInspection.decideAssignment(technician(branch), job.id(),
                new AssignmentDecisionRequest(
                        technicianInspection.job(technician(branch), job.id()).version(), null),
                true);
        return job.id();
    }

    /** Master-library config the pin must freeze: field + options, bands, evidence, reasons. */
    private void attachItemConfig(String itemVersionId) {
        OptionSetDto set = optionSets.insert("T5SET" + RUN, "T5 option set " + RUN,
                null, 0, "ACTIVE", "BUSINESS", null, null);
        OptionValueDto option = optionSets.insertValue(set.id(), "OPT_A", "Option A",
                "option.t5.a", null, 0, null, "ACTIVE");
        String fieldId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_issue_fields
                    (id, item_version_id, field_code, label, input_type, option_set_id,
                     is_required, decimal_places, allow_multiple, allow_free_text, sort_order,
                     field_role, created_at, updated_at)
                VALUES (?, ?, ?, 'T5 field', 'SELECT', ?, FALSE, 0, FALSE, FALSE, 900,
                        'T5_ROLE', NOW(6), NOW(6))
                """, fieldId, itemVersionId, FIELD_CODE, set.id());
        jdbc.update("""
                INSERT INTO platform_issue_field_options (id, issue_field_id, option_value_id)
                VALUES (?, ?, ?)
                """, UUID.randomUUID().toString(), fieldId, option.id());
        jdbc.update("""
                INSERT INTO platform_score_bands
                    (id, item_version_id, result_code, min_score, max_score, default_score,
                     criteria, sort_order, created_at, updated_at)
                VALUES (?, ?, 'T5_CUSTOM', 10, 20, 15, 'T5 criteria', 0, NOW(6), NOW(6))
                """, UUID.randomUUID().toString(), itemVersionId);
        jdbc.update("""
                INSERT INTO platform_evidence_rules
                    (id, item_version_id, result_code, min_photos, min_videos, min_notes_chars,
                     required_evidence_type, created_at, updated_at)
                VALUES (?, ?, 'T5_EVIDENCE', 2, 0, 0, NULL, NOW(6), NOW(6))
                """, UUID.randomUUID().toString(), itemVersionId);
        jdbc.update("""
                INSERT INTO platform_measurement_bands
                    (id, item_version_id, field_code, unit_code, direction, min_value, max_value,
                     result_code, default_score, label, sort_order, created_at, updated_at)
                VALUES (?, ?, ?, 'MM', 'LOWER_IS_BETTER', 0, 10, 'T5_MEASURE', 50,
                        'T5 band', 0, NOW(6), NOW(6))
                """, UUID.randomUUID().toString(), itemVersionId, FIELD_CODE);
        jdbc.update("""
                INSERT INTO platform_item_version_reason_codes
                    (item_version_id, reason_code, sort_order) VALUES (?, 'T5_REASON', 0)
                """, itemVersionId);
    }

    /** One option-backed field plus an allowed result, no bands (execution path). */
    private void attachOptionField(String itemVersionId) {
        OptionSetDto set = optionSets.insert("T5OS" + RUN, "T5 exec set " + RUN,
                null, 0, "ACTIVE", "BUSINESS", null, null);
        OptionValueDto option = optionSets.insertValue(set.id(), "OPT_A", "Option A",
                "option.t5.a", null, 0, null, "ACTIVE");
        String fieldId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_issue_fields
                    (id, item_version_id, field_code, label, input_type, option_set_id,
                     is_required, decimal_places, allow_multiple, allow_free_text, sort_order,
                     created_at, updated_at)
                VALUES (?, ?, ?, 'T5 exec field', 'SELECT', ?, FALSE, 0, FALSE, FALSE, 900,
                        NOW(6), NOW(6))
                """, fieldId, itemVersionId, FIELD_CODE, set.id());
        jdbc.update("""
                INSERT INTO platform_issue_field_options (id, issue_field_id, option_value_id)
                VALUES (?, ?, ?)
                """, UUID.randomUUID().toString(), fieldId, option.id());
        jdbc.update("""
                INSERT INTO platform_item_version_result_options
                    (item_version_id, result_code, sort_order) VALUES (?, 'T5_RESULT', 90)
                """, itemVersionId);
        // An explicit zero rule keeps the execution save free of default
        // evidence minimums (requirements() only defaults when no rule exists).
        jdbc.update("""
                INSERT INTO platform_evidence_rules
                    (id, item_version_id, result_code, min_photos, min_videos, min_notes_chars,
                     required_evidence_type, created_at, updated_at)
                VALUES (?, ?, 'T5_RESULT', 0, 0, 0, NULL, NOW(6), NOW(6))
                """, UUID.randomUUID().toString(), itemVersionId);
    }

    // -------------------------------------------------------------- tests

    @Test
    void jobCreationPinsTheVersionAndTheChecklistFreezesEveryServedTemplateField() {
        Seeded seeded = seedPublishedTemplate(true);
        attachItemConfig(seeded.item1VersionId());
        Branch branch = branch();
        String jobId = createAcceptedJob(branch, seeded.versionId());

        assertEquals(seeded.versionId(), jdbc.queryForObject(
                        "SELECT template_version_id FROM platform_jobs WHERE id = ?",
                        String.class, jobId),
                "job creation pins the published template version");

        ChecklistDto first = technicianInspection.checklist(technician(branch), jobId);
        String snapshotJson = pinnedSnapshot(jobId);
        String pinId = pinnedId(jobId);
        String hash = first.pinned().snapshotHash();
        assertEquals(sha256Hex(snapshotJson), hash,
                "the served hash is the content hash of the pinned bytes");
        assertTrue(snapshotJson.contains("\"schemaVersion\":3"));
        assertTrue(snapshotJson.contains(seeded.versionId()));

        ChecklistItemDto itemBefore = item(first, seeded.item1VersionId());
        IssueFieldDto fieldBefore = field(itemBefore);
        ScoreBandDto bandBefore = itemBefore.scoreBands().stream()
                .filter(band -> "T5_CUSTOM".equals(band.resultCode())).findFirst().orElseThrow();
        EvidenceRuleDto evidenceBefore = itemBefore.evidenceRules().stream()
                .filter(rule -> "T5_EVIDENCE".equals(rule.resultCode())).findFirst().orElseThrow();
        MeasurementBandDto measureBefore = itemBefore.measurementBands().stream()
                .filter(band -> "T5_MEASURE".equals(band.resultCode())).findFirst().orElseThrow();
        ChecklistStageDto roadBefore = stage(first, "road");
        assertEquals("pre-drive", roadBefore.prerequisiteStageCode());

        mutateLiveTemplateAndMaster(seeded);

        ChecklistDto second = technicianInspection.checklist(technician(branch), jobId);
        assertEquals(snapshotJson, pinnedSnapshot(jobId),
                "the pinned snapshot JSON stays byte-identical");
        assertEquals(pinId, pinnedId(jobId), "no silent re-pin");
        assertEquals(hash, second.pinned().snapshotHash());
        assertEquals(seeded.versionId(), second.pinned().templateVersionId());

        ChecklistItemDto itemRowAfter = item(second, seeded.item1VersionId());
        IssueFieldDto fieldAfter = field(itemRowAfter);
        assertEquals(itemBefore.labelEn(), itemRowAfter.labelEn(), "item label");
        assertEquals(itemBefore.categoryCode(), itemRowAfter.categoryCode());
        assertEquals(itemBefore.sortOrder(), itemRowAfter.sortOrder(), "template ordering");
        assertEquals(itemBefore.resultOptions(), itemRowAfter.resultOptions(), "result options");
        assertEquals(itemBefore.reasonCodes(), itemRowAfter.reasonCodes(), "reason codes");
        assertEquals(fieldBefore.fieldRole(), fieldAfter.fieldRole(), "field role");
        assertEquals(fieldBefore.labelEn(), fieldAfter.labelEn());
        assertEquals(fieldBefore.allowedOptionCodes(), fieldAfter.allowedOptionCodes());
        assertEquals(fieldBefore.options().stream().map(OptionDto::labelEn).toList(),
                fieldAfter.options().stream().map(OptionDto::labelEn).toList(),
                "option labels");
        assertEquals(bandBefore, itemRowAfter.scoreBands().stream()
                .filter(band -> "T5_CUSTOM".equals(band.resultCode())).findFirst().orElseThrow(),
                "score bands");
        assertEquals(evidenceBefore, itemRowAfter.evidenceRules().stream()
                .filter(rule -> "T5_EVIDENCE".equals(rule.resultCode())).findFirst().orElseThrow(),
                "evidence rules");
        assertEquals(measureBefore.fieldCode(), itemRowAfter.measurementBands().stream()
                .filter(band -> "T5_MEASURE".equals(band.resultCode())).findFirst()
                .orElseThrow().fieldCode(), "measurement bands");
        assertEquals(measureBefore.labelEn(), itemRowAfter.measurementBands().stream()
                .filter(band -> "T5_MEASURE".equals(band.resultCode())).findFirst()
                .orElseThrow().labelEn(), "measurement band labels");
        assertEquals(0, measureBefore.maxValue().compareTo(itemRowAfter.measurementBands()
                .stream().filter(band -> "T5_MEASURE".equals(band.resultCode()))
                .findFirst().orElseThrow().maxValue()), "measurement band bounds");
        assertEquals(roadBefore, stage(second, "road"), "stage rows and prerequisite");

        // Non-tautology: the live rows really changed.
        assertEquals("MUTATED item label", jdbc.queryForObject(
                "SELECT label FROM platform_item_versions WHERE id = ?",
                String.class, seeded.item1VersionId()));
        assertEquals("MUTATED stage", jdbc.queryForObject("""
                SELECT name_en FROM platform_template_stages
                WHERE template_version_id = ? AND code = 'road'
                """, String.class, seeded.versionId()));
        assertEquals(0, jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_item_version_reason_codes
                WHERE item_version_id = ?
                """, Integer.class, seeded.item1VersionId()));
        assertEquals("RETIRED", jdbc.queryForObject("""
                SELECT v.status FROM platform_option_values v
                JOIN platform_issue_field_options ifo ON ifo.option_value_id = v.id
                JOIN platform_issue_fields f ON f.id = ifo.issue_field_id
                WHERE f.item_version_id = ? AND f.field_code = ?
                """, String.class, seeded.item1VersionId(), FIELD_CODE));
    }

    @Test
    void stageRulesRunOnThePinnedStagesAfterTheLiveStageRowsChange() {
        Seeded seeded = seedPublishedTemplate(true);
        attachOptionField(seeded.item1VersionId());
        Branch branch = branch();
        String jobId = createAcceptedJob(branch, seeded.versionId());
        CurrentUser tech = technician(branch);
        technicianInspection.checklist(tech, jobId);

        // Live stage rows now say "no prerequisite" and carry another name.
        jdbc.update("""
                UPDATE platform_template_stages SET prerequisite_stage_code = NULL,
                       name_en = 'MUTATED stage'
                WHERE template_version_id = ? AND code = 'road'
                """, seeded.versionId());
        assertEquals(0, jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_template_stages
                WHERE template_version_id = ? AND code = 'road'
                  AND prerequisite_stage_code IS NOT NULL
                """, Integer.class, seeded.versionId()));

        // The live option is retired; the pinned option still validates and
        // renders the stored answer.
        jdbc.update("""
                UPDATE platform_option_values SET status = 'RETIRED', label = 'MUTATED option'
                WHERE id = (SELECT option_value_id FROM platform_issue_field_options ifo
                            JOIN platform_issue_fields f ON f.id = ifo.issue_field_id
                            WHERE f.item_version_id = ? AND f.field_code = ?)
                """, seeded.item1VersionId(), FIELD_CODE);
        var saved = saveOrFail(tech, jobId, seeded.item1Code(),
                new AssessmentRequest(
                        null, System.currentTimeMillis(), "T5_RESULT", null, null, null, null,
                        null, List.of(new IssueValueDto(FIELD_CODE, null, "OPT_A", null, null,
                        null)), List.of()),
                "tpl5-save-" + RUN);
        assertEquals("OPT_A", saved.issueValues().get(0).optionValueCode());
        assertEquals("Option A", field(item(technicianInspection.checklist(tech, jobId),
                seeded.item1VersionId())).options().get(0).labelEn(),
                "the served option label is the pinned one, never the retired live row");
        assertEquals("MUTATED option", jdbc.queryForObject("""
                SELECT label FROM platform_option_values
                WHERE id = (SELECT option_value_id FROM platform_issue_field_options ifo
                            JOIN platform_issue_fields f ON f.id = ifo.issue_field_id
                            WHERE f.item_version_id = ? AND f.field_code = ?)
                """, String.class, seeded.item1VersionId(), FIELD_CODE));

        // Scenario A: the prerequisite stage is incomplete -> the pinned rule
        // blocks the dependent stage even though the live row has no prerequisite.
        jdbc.update("UPDATE platform_assessments SET result_code = 'NOT_CHECKED', reason_code = NULL WHERE job_id = ? AND item_code = ?",
                jobId, seeded.item1Code());
        insertAssessment(jobId, seeded.item2VersionId(), seeded.item2Code(),
                "NOT_APPLICABLE", "NOT_REQUIRED");
        SummaryDto incomplete = technicianInspection.summary(tech, jobId);
        assertTrue(hasCode(incomplete.blockers(), "STAGE_PREREQUISITE_INCOMPLETE"),
                () -> "pinned prerequisite must block: " + incomplete.blockers());

        // Scenario B: a recorded block (unable + reason) is an authorised
        // exception: warning, never the prerequisite blocker, never a pass.
        jdbc.update("UPDATE platform_assessments SET result_code = 'COULD_NOT_VERIFY', reason_code = 'VEHICLE_UNSAFE' WHERE job_id = ? AND item_code = ?",
                jobId, seeded.item2Code());
        SummaryDto recorded = technicianInspection.summary(tech, jobId);
        assertTrue(hasCode(recorded.warnings(), "STAGE_BLOCKED_RECORDED"));
        assertFalse(hasCode(recorded.blockers(), "STAGE_PREREQUISITE_INCOMPLETE"));

        // Scenario C: completing the prerequisite stage unblocks the dependent one.
        jdbc.update("UPDATE platform_assessments SET result_code = 'NOT_APPLICABLE', reason_code = 'NOT_REQUIRED' WHERE job_id = ? AND item_code = ?",
                jobId, seeded.item1Code());
        jdbc.update("UPDATE platform_assessments SET result_code = 'NOT_APPLICABLE', reason_code = 'NOT_REQUIRED' WHERE job_id = ? AND item_code = ?",
                jobId, seeded.item2Code());
        SummaryDto unblocked = technicianInspection.summary(tech, jobId);
        assertFalse(hasCode(unblocked.blockers(), "STAGE_PREREQUISITE_INCOMPLETE"),
                () -> "a complete prerequisite must unblock: " + unblocked.blockers());
    }

    @Test
    void selfServiceListServesOnlyPublishedOptedInVersionsOfTheAvailabilityRule() {
        Seeded seeded = seedPublishedTemplate(false);
        Branch branch = branch();
        UUID orgId = UUID.fromString(branch.orgId());
        jdbc.update("""
                UPDATE workshops SET technician_create_jobs = TRUE
                WHERE id = UNHEX(REPLACE(?, '-', ''))
                """, branch.workshopId());

        assertFalse(selfServiceVersionIds(branch).contains(seeded.versionId()),
                "self-service defaults to off (JC-03)");

        platformTemplates.updateSelfService(platformAdmin(), seeded.templateId(),
                seeded.versionId(), true);
        assertTrue(selfServiceVersionIds(branch).contains(seeded.versionId()));

        List<SelfServiceTemplateDto> served =
                technicianInspection.availableSelfServiceTemplates(technician(branch));
        SelfServiceTemplateDto entry = served.stream()
                .filter(template -> template.versionId().equals(seeded.versionId()))
                .findFirst().orElseThrow();
        assertEquals(2, entry.itemCount());
        assertEquals(2, entry.items().size(), "the detail payload is prefetched offline");

        platformTemplates.updateSelfService(platformAdmin(), seeded.templateId(),
                seeded.versionId(), false);
        assertFalse(selfServiceVersionIds(branch).contains(seeded.versionId()));

        // A draft version is never listed, only the current published one.
        platformTemplates.updateSelfService(platformAdmin(), seeded.templateId(),
                seeded.versionId(), true);
        platformTemplates.createDraft(platformAdmin(), seeded.templateId());
        String draftVersionId = jdbc.queryForObject("""
                SELECT id FROM platform_template_versions
                WHERE template_id = ? AND status = 'DRAFT'
                """, String.class, seeded.templateId());
        List<String> withDraft = selfServiceVersionIds(branch);
        assertTrue(withDraft.contains(seeded.versionId()));
        assertFalse(withDraft.contains(draftVersionId), "draft versions are not consumable");
        assertTrue(jobStore.availableSelfServiceTemplates(branch.workshopId(), orgId).stream()
                .noneMatch(row -> row.versionId().equals(draftVersionId)));

        // Retiring the template removes it from the same rule.
        jdbc.update("UPDATE platform_templates SET status = 'RETIRED' WHERE id = ?",
                seeded.templateId());
        assertFalse(selfServiceVersionIds(branch).contains(seeded.versionId()));
    }

    @Test
    void crossTenantTemplatePinIsANeutralNotFound() {
        Seeded seeded = seedPublishedTemplate(false);
        Branch branch = branch();
        Map<String, Object> other = jdbc.queryForMap("""
                SELECT LOWER(BIN_TO_UUID(w.id)) AS workshop_id,
                       LOWER(BIN_TO_UUID(w.organisation_id)) AS org_id
                FROM workshops w
                WHERE w.status = 'ACTIVE'
                  AND w.organisation_id <> UNHEX(REPLACE(?, '-', ''))
                LIMIT 1
                """, branch.orgId());
        String otherWorkshopId = other.get("workshop_id").toString();
        String otherOrgId = other.get("org_id").toString();
        UUID ownerOrg = UUID.fromString(branch.orgId());
        UUID otherOrg = UUID.fromString(otherOrgId);

        // The published template belongs to the first branch only.
        jdbc.update("""
                UPDATE platform_templates
                SET scope = 'WORKSHOP', workshop_id = ?,
                    organisation_id = UNHEX(REPLACE(?, '-', ''))
                WHERE id = ?
                """, branch.workshopId(), branch.orgId(), seeded.templateId());

        assertTrue(jobStore.templateVersion(seeded.versionId(), branch.workshopId(), ownerOrg)
                .isPresent());
        assertTrue(jobStore.templateVersion(seeded.versionId(), otherWorkshopId, otherOrg)
                .isEmpty(), "cross-tenant pin is a neutral not-found");
        assertTrue(jobStore.availableTemplates(branch.workshopId(), ownerOrg).stream()
                .anyMatch(row -> row.versionId().equals(seeded.versionId())));
        assertFalse(jobStore.availableTemplates(otherWorkshopId, otherOrg).stream()
                .anyMatch(row -> row.versionId().equals(seeded.versionId())));

        // The real pin path maps that to 404 TEMPLATE_NOT_FOUND.
        CurrentUser otherAdmin = new CurrentUser(UUID.randomUUID(), "other.admin@test",
                "WORKSHOP_ADMIN", UUID.fromString(otherWorkshopId), null);
        ApiException notFound = assertThrows(ApiException.class, () -> workshopJobs.create(
                otherAdmin, jobRequest(seeded.versionId()), "tpl5-cross-" + UUID.randomUUID()));
        assertEquals("TEMPLATE_NOT_FOUND", notFound.code());
        assertEquals(404, notFound.status().value());
    }

    @Test
    void checklistServesExactlyTheIncludedCategoriesAndItems() {
        Seeded seeded = seedPublishedTemplate(false);
        Branch branch = branch();

        // Execution content is the included set, the same single inclusion
        // model publish validates. M1-12 pins the snapshot at job creation,
        // so the exclusion has to exist before the job is created.
        jdbc.update("""
                UPDATE platform_template_categories SET included = FALSE
                WHERE template_version_id = ?
                  AND category_id = (SELECT i.category_id FROM platform_item_versions v
                                     JOIN platform_items i ON i.id = v.item_id
                                     WHERE v.id = ?)
                """, seeded.versionId(), seeded.item2VersionId());
        String jobId = createAcceptedJob(branch, seeded.versionId());

        ChecklistDto checklist = technicianInspection.checklist(technician(branch), jobId);
        assertTrue(checklist.items().stream()
                        .anyMatch(row -> seeded.item1VersionId().equals(row.itemVersionId())),
                "the included category is still served");
        assertFalse(checklist.items().stream()
                        .anyMatch(row -> seeded.item2VersionId().equals(row.itemVersionId())),
                "an excluded category is never execution content");
        assertFalse(pinnedSnapshot(jobId).contains(seeded.item2VersionId()),
                "the pin freezes the filtered set, not the excluded row");
    }

    // ------------------------------------------------------------ helpers

    private void mutateLiveTemplateAndMaster(Seeded seeded) {
        jdbc.update("UPDATE platform_item_versions SET label = 'MUTATED item label' WHERE id = ?",
                seeded.item1VersionId());
        jdbc.update("""
                UPDATE platform_score_bands SET criteria = 'MUTATED criteria',
                       default_score = min_score
                WHERE item_version_id = ? AND result_code = 'T5_CUSTOM'
                """, seeded.item1VersionId());
        jdbc.update("""
                UPDATE platform_evidence_rules SET min_photos = 9
                WHERE item_version_id = ? AND result_code = 'T5_EVIDENCE'
                """, seeded.item1VersionId());
        jdbc.update("""
                UPDATE platform_issue_fields SET field_role = 'MUTATED_ROLE',
                       label = 'MUTATED field'
                WHERE item_version_id = ? AND field_code = ?
                """, seeded.item1VersionId(), FIELD_CODE);
        jdbc.update("""
                UPDATE platform_option_values SET label = 'MUTATED option',
                       status = 'RETIRED'
                WHERE id = (SELECT option_value_id FROM platform_issue_field_options ifo
                            JOIN platform_issue_fields f ON f.id = ifo.issue_field_id
                            WHERE f.item_version_id = ? AND f.field_code = ?)
                """, seeded.item1VersionId(), FIELD_CODE);
        jdbc.update("""
                UPDATE platform_measurement_bands SET label = 'MUTATED band'
                WHERE item_version_id = ? AND result_code = 'T5_MEASURE'
                """, seeded.item1VersionId());
        jdbc.update("DELETE FROM platform_item_version_reason_codes WHERE item_version_id = ?",
                seeded.item1VersionId());
        jdbc.update("""
                INSERT INTO platform_item_version_result_options
                    (item_version_id, result_code, sort_order) VALUES (?, 'T5_LIVE_RESULT', 91)
                """, seeded.item1VersionId());
        jdbc.update("""
                UPDATE platform_template_stages SET name_en = 'MUTATED stage',
                       prerequisite_stage_code = NULL
                WHERE template_version_id = ? AND code = 'road'
                """, seeded.versionId());
        jdbc.update("""
                UPDATE platform_template_items SET sort_order = sort_order + 100
                WHERE template_version_id = ?
                """, seeded.versionId());
        jdbc.update("""
                UPDATE platform_template_categories SET included = FALSE
                WHERE template_version_id = ?
                  AND category_id = (SELECT i.category_id FROM platform_item_versions v
                                     JOIN platform_items i ON i.id = v.item_id WHERE v.id = ?)
                """, seeded.versionId(), seeded.item1VersionId());
    }

    private String pinnedSnapshot(String jobId) {
        return jdbc.queryForObject(
                "SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                String.class, jobId);
    }

    private String pinnedId(String jobId) {
        return jdbc.queryForObject(
                "SELECT id FROM platform_job_checklists WHERE job_id = ?", String.class, jobId);
    }

    private List<String> selfServiceVersionIds(Branch branch) {
        return jobStore.availableSelfServiceTemplates(branch.workshopId(),
                        UUID.fromString(branch.orgId()))
                .stream().map(row -> row.versionId()).toList();
    }

    private AssessmentDto saveOrFail(
            CurrentUser tech, String jobId, String itemCode,
            AssessmentRequest request,
            String idempotencyKey) {
        try {
            return technicianInspection.saveAssessment(tech, jobId, itemCode, request,
                    idempotencyKey);
        } catch (ApiException exception) {
            throw new AssertionError(exception.code() + " " + exception.issues(), exception);
        }
    }

    private void insertAssessment(String jobId, String itemVersionId, String itemCode,
                                  String resultCode, String reasonCode) {
        jdbc.update("""
                INSERT INTO platform_assessments
                    (id, job_id, item_version_id, item_code, result_code, severity_code, state,
                     server_revision, conflict_state, assessed_by, reason_code, created_at,
                     updated_at, version)
                VALUES (?, ?, ?, ?, ?, NULL, 'COMPLETE', 1, 'NONE', ?, ?, NOW(6), NOW(6), 0)
                """, UUID.randomUUID().toString(), jobId, itemVersionId, itemCode, resultCode,
                ACTOR, reasonCode);
    }

    private static ChecklistItemDto item(ChecklistDto checklist, String itemVersionId) {
        return checklist.items().stream()
                .filter(item -> itemVersionId.equals(item.itemVersionId()))
                .findFirst().orElseThrow();
    }

    private static IssueFieldDto field(ChecklistItemDto item) {
        return item.issueFields().stream()
                .filter(field -> FIELD_CODE.equals(field.fieldCode()))
                .findFirst().orElseThrow();
    }

    private static ChecklistStageDto stage(ChecklistDto checklist, String code) {
        return checklist.stages().stream()
                .filter(stage -> code.equals(stage.code()))
                .findFirst().orElseThrow();
    }

    private static boolean hasCode(List<com.truereport.technician.api.TechnicianDtos.BlockerDto>
                                              rows, String code) {
        return rows != null && rows.stream().anyMatch(row -> code.equals(row.code()));
    }

    private static String sha256Hex(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }
}
