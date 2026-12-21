package com.truereport.technician;

import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.AssignTechnicianRequest;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.JobDto;
import com.truereport.localization.TranslationGate;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentTranslationService;
import com.truereport.shared.i18n.LanguageCatalog;
import com.truereport.shared.security.CurrentUser;
import com.truereport.technician.api.TechnicianDtos.AssessmentRequest;
import com.truereport.technician.api.TechnicianDtos.AssignmentDecisionRequest;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.technician.api.TechnicianDtos.IssueValueDto;
import com.truereport.technician.api.TechnicianDtos.SummaryDto;
import com.truereport.technician.api.TechnicianDtos.SyncMutation;
import com.truereport.technician.api.TechnicianDtos.SyncRequest;
import com.truereport.technician.api.TechnicianDtos.SyncResult;
import com.truereport.templates.config.PlatformTemplateDtos.CreateTemplateRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import com.truereport.templates.config.PlatformTemplateService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M1-12: snapshot pin guarantees.
 *
 * <p>The pin is created in the same transaction as the job (admin- and
 * technician-created, and the offline replay that reuses the create), it
 * freezes the entire executed configuration - including resolved translations
 * and the scoring inputs - and every execution surface reads only the pin. An
 * existing pin that does not verify is a hard conflict; a job created before
 * M1-12 (no pin) is repaired on first read and a concurrent repair re-reads the
 * winner. Sync mutations that carry another pin hash are rejected and recorded
 * as conflicts instead of being applied to changed configuration.</p>
 *
 * <p>Every mutation runs inside the rolled-back test transaction.</p>
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.review.gate=off",
        "truereport.templates.stages.enabled=true",
        "truereport.billing.enforcement.enabled=false",
})
@Transactional
class SnapshotPinGuaranteesIntegrationTest {

    private static final String RUN =
            UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String FIELD_CODE = "M12F" + RUN;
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
    private JobSnapshotPinService pinService;
    @Autowired
    private TechnicianStore technicianStore;
    @Autowired
    private ContentTranslationService contentTranslations;
    @Autowired
    private LanguageCatalog languageCatalog;
    @Autowired
    private TranslationGate translationGate;
    @Autowired
    private com.truereport.masterdata.config.OptionSetRepository optionSets;

    // ------------------------------------------------------------ fixtures

    private record Seeded(String templateId, String versionId, String item1VersionId,
                          String item2VersionId, String item1Code, String item2Code) {
    }

    private record Branch(String workshopId, String orgId, String techId) {
    }

    private CurrentUser platformAdmin() {
        return new CurrentUser(UUID.randomUUID(), "m112@test", "PLATFORM_ADMIN", null, null);
    }

    private CurrentUser workshopAdmin(Branch branch) {
        return new CurrentUser(UUID.randomUUID(), "m112.admin@test", "WORKSHOP_ADMIN",
                UUID.fromString(branch.workshopId()), null);
    }

    private CurrentUser technician(Branch branch) {
        return new CurrentUser(UUID.fromString(branch.techId()), "m112.tech@test", "TECHNICIAN",
                UUID.fromString(branch.workshopId()), null, UUID.fromString(branch.orgId()),
                "WORKSHOP", null, java.util.Set.of(UUID.fromString(branch.workshopId())));
    }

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

    private Seeded seedPublishedTemplate() {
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
        String code = "M12-" + RUN + "-" + SEQ.incrementAndGet();
        var created = platformTemplates.create(admin, new CreateTemplateRequest(
                code, "QA M1-12 Template " + code, "QA M1-12", Map.of()));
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

    private String itemLabel(String versionId, String itemVersionId) {
        return technicianStore.items(versionId).stream()
                .filter(item -> item.itemVersionId().equals(itemVersionId))
                .findFirst().orElseThrow().labelEn();
    }

    private CreateJobRequest jobRequest(String versionId) {
        String cleanHex = UUID.randomUUID().toString().replace("-", "").replaceAll("[IOQ]", "X");
        String vin = ("9BWZZZ377" + cleanHex).substring(0, 17).toUpperCase();
        return new CreateJobRequest(versionId, "QA M1-12 Customer", "+971500000041",
                "qa-m112@test.local", vin, "Toyota", "Camry", 2024, "PLT-12",
                1000, "KM", "AUTOMATIC", "PETROL", "en", null, null, true);
    }

    private String createAcceptedJob(Branch branch, String versionId) {
        JobDto job = workshopJobs.create(workshopAdmin(branch), jobRequest(versionId),
                "m112-job-" + UUID.randomUUID());
        workshopJobs.assign(workshopAdmin(branch), job.id(),
                new AssignTechnicianRequest(branch.techId(), "QA assign", job.version()));
        technicianInspection.decideAssignment(technician(branch), job.id(),
                new AssignmentDecisionRequest(
                        technicianInspection.job(technician(branch), job.id()).version(), null),
                true);
        return job.id();
    }

    /** One option-backed field plus an allowed result, no bands (execution path). */
    private void attachOptionField(String itemVersionId) {
        com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto set =
                optionSets.insert("M12OS" + RUN, "M12 exec set " + RUN, null, 0, "ACTIVE",
                        "BUSINESS", null, null);
        com.truereport.masterdata.config.PlatformMasterDtos.OptionValueDto option =
                optionSets.insertValue(set.id(), "OPT_A", "Option A", "option.m12.a", null, 0,
                        null, "ACTIVE");
        String fieldId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_issue_fields
                    (id, item_version_id, field_code, label, input_type, option_set_id,
                     is_required, decimal_places, allow_multiple, allow_free_text, sort_order,
                     created_at, updated_at)
                VALUES (?, ?, ?, 'M12 exec field', 'SELECT', ?, FALSE, 0, FALSE, FALSE, 900,
                        NOW(6), NOW(6))
                """, fieldId, itemVersionId, FIELD_CODE, set.id());
        jdbc.update("""
                INSERT INTO platform_issue_field_options (id, issue_field_id, option_value_id)
                VALUES (?, ?, ?)
                """, UUID.randomUUID().toString(), fieldId, option.id());
        jdbc.update("""
                INSERT INTO platform_item_version_result_options
                    (item_version_id, result_code, sort_order) VALUES (?, 'M12_RESULT', 90)
                """, itemVersionId);
        jdbc.update("""
                INSERT INTO platform_evidence_rules
                    (id, item_version_id, result_code, min_photos, min_videos, min_notes_chars,
                     required_evidence_type, created_at, updated_at)
                VALUES (?, ?, 'M12_RESULT', 0, 0, 0, NULL, NOW(6), NOW(6))
                """, UUID.randomUUID().toString(), itemVersionId);
    }

    // -------------------------------------------------------------- tests

    @Test
    void pinExistsImmediatelyAfterCreateForAdminAndTechnician() {
        Seeded seeded = seedPublishedTemplate();
        Branch branch = branch();

        JobDto adminJob = workshopJobs.create(workshopAdmin(branch), jobRequest(seeded.versionId()),
                "m112-admin-" + UUID.randomUUID());
        assertEquals(1, pinCount(adminJob.id()),
                "the admin-created job is pinned in the create transaction");
        assertEquals(sha256Hex(pinnedSnapshot(adminJob.id())), pinnedHash(adminJob.id()),
                "the stored hash is the content hash of the pinned bytes");
        assertTrue(pinnedSnapshot(adminJob.id()).contains("\"schemaVersion\":3"));
        assertEquals(seeded.versionId(), jdbc.queryForObject(
                "SELECT template_version_id FROM platform_job_checklists WHERE job_id = ?",
                String.class, adminJob.id()));

        jdbc.update("""
                UPDATE workshops SET technician_create_jobs = TRUE
                WHERE id = UNHEX(REPLACE(?, '-', ''))
                """, branch.workshopId());
        platformTemplates.updateSelfService(platformAdmin(), seeded.templateId(),
                seeded.versionId(), true);
        var techJob = technicianInspection.createJob(technician(branch),
                jobRequest(seeded.versionId()), "m112-tech-" + UUID.randomUUID());
        assertEquals(1, pinCount(techJob.id()),
                "the technician-created job is pinned in the create transaction");
        assertEquals(sha256Hex(pinnedSnapshot(techJob.id())), pinnedHash(techJob.id()));
    }

    @Test
    void saveAndSummaryUseThePinBeforeAnyChecklistRead() {
        Seeded seeded = seedPublishedTemplate();
        attachOptionField(seeded.item1VersionId());
        Branch branch = branch();
        String jobId = createAcceptedJob(branch, seeded.versionId());
        CurrentUser tech = technician(branch);

        // The live configuration changes after the pin, before any checklist
        // read: the option, the result option and the field are gone.
        jdbc.update("""
                DELETE FROM platform_issue_field_options WHERE issue_field_id =
                    (SELECT id FROM platform_issue_fields
                     WHERE item_version_id = ? AND field_code = ?)
                """, seeded.item1VersionId(), FIELD_CODE);
        jdbc.update("""
                DELETE FROM platform_issue_fields WHERE item_version_id = ? AND field_code = ?
                """, seeded.item1VersionId(), FIELD_CODE);
        jdbc.update("""
                DELETE FROM platform_item_version_result_options
                WHERE item_version_id = ? AND result_code = 'M12_RESULT'
                """, seeded.item1VersionId());

        var saved = technicianInspection.saveAssessment(tech, jobId, seeded.item1Code(),
                new AssessmentRequest(null, 1L, "M12_RESULT", null, null, null, null, null,
                        List.of(new IssueValueDto(FIELD_CODE, null, "OPT_A", null, null, null)),
                        List.of()),
                "m112-save-" + RUN);
        assertEquals("M12_RESULT", saved.resultCode(),
                "the save validated against the pin, not the deleted live rows");
        SummaryDto summary = technicianInspection.summary(tech, jobId);
        assertNotNull(summary, "the summary is served from the pin");
        assertEquals(1, pinCount(jobId), "no re-pin on save/summary");
    }

    @Test
    void translationsAreFrozenInThePin() {
        Seeded seeded = seedPublishedTemplate();
        Branch branch = branch();
        String lang = servedNonDefaultLanguage();
        String english = itemLabel(seeded.versionId(), seeded.item1VersionId());
        String translationId = UUID.randomUUID().toString();
        insertItemLabelTranslation(translationId, seeded.item1VersionId(), lang, "PINNED label",
                english);

        String jobId = createAcceptedJob(branch, seeded.versionId());
        String hashAtPin = pinnedHash(jobId);

        // A later translation edit must not reach the job.
        jdbc.update("UPDATE content_translation SET body = 'EDITED label' WHERE id = ?",
                translationId);
        ChecklistDto served = inLanguage(lang,
                () -> technicianInspection.checklist(technician(branch), jobId));
        String label = served.items().stream()
                .filter(item -> seeded.item1VersionId().equals(item.itemVersionId()))
                .findFirst().orElseThrow().label();
        assertEquals("PINNED label", label, "the served translation is the pinned one");
        assertEquals("EDITED label", jdbc.queryForObject(
                "SELECT body FROM content_translation WHERE id = ?", String.class,
                translationId));
        assertEquals(hashAtPin, pinnedHash(jobId), "no re-pin after the translation edit");
    }

    @Test
    void corruptPinIsAConflictNeverALiveFallback() {
        Seeded seeded = seedPublishedTemplate();
        Branch branch = branch();
        String jobId = createAcceptedJob(branch, seeded.versionId());
        CurrentUser tech = technician(branch);
        String goodJson = pinnedSnapshot(jobId);
        String goodHash = pinnedHash(jobId);

        // 1. Content changed under the stored hash.
        jdbc.update("UPDATE platform_job_checklists SET snapshot_json = ? WHERE job_id = ?",
                goodJson + " ", jobId);
        assertPinConflict(() -> technicianInspection.checklist(tech, jobId));
        assertPinConflict(() -> technicianInspection.summary(tech, jobId));
        assertPinConflict(() -> technicianInspection.saveAssessment(tech, jobId,
                seeded.item1Code(), new AssessmentRequest(null, 1L,
                        "NO_ISSUE_OBSERVED", null, null, null, null, null, List.of(), List.of()),
                "m112-corrupt-" + RUN));
        assertEquals(goodJson + " ", pinnedSnapshot(jobId), "the corrupt pin is never rewritten");

        // 2. Unreadable payload with a matching hash.
        jdbc.update("""
                UPDATE platform_job_checklists SET snapshot_json = 'not-json', snapshot_hash = ?
                WHERE job_id = ?
                """, sha256Hex("not-json"), jobId);
        assertPinConflict(() -> technicianInspection.checklist(tech, jobId));

        // 3. Pin row names another template version than the job.
        platformTemplates.createDraft(platformAdmin(), seeded.templateId());
        String otherVersion = jdbc.queryForObject("""
                SELECT id FROM platform_template_versions
                WHERE template_id = ? AND status = 'DRAFT'
                """, String.class, seeded.templateId());
        jdbc.update("""
                UPDATE platform_job_checklists SET snapshot_json = ?, snapshot_hash = ?,
                       template_version_id = ?
                WHERE job_id = ?
                """, goodJson, goodHash, otherVersion, jobId);
        assertPinConflict(() -> technicianInspection.checklist(tech, jobId));

        // Restoring the verified row serves again - the conflict never re-pinned.
        jdbc.update("""
                UPDATE platform_job_checklists SET snapshot_json = ?, snapshot_hash = ?,
                       template_version_id = ?
                WHERE job_id = ?
                """, goodJson, goodHash, seeded.versionId(), jobId);
        assertEquals(goodHash,
                technicianInspection.checklist(tech, jobId).pinned().snapshotHash());
    }

    @Test
    void scoringUsesThePinnedWeightsRuleAndBoundaries() {
        Seeded seeded = seedPublishedTemplate();
        Branch branch = branch();
        String cat1 = categoryIdOf(seeded.item1VersionId());
        String cat2 = categoryIdOf(seeded.item2VersionId());

        jdbc.update("UPDATE platform_scoring_rules SET active = FALSE WHERE active = TRUE");
        String ruleId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_scoring_rules
                    (id, code, name, active, category_weight_mode,
                     hard_fail_cap_enabled, hard_fail_cap_grade, pending_approval,
                     created_at, updated_at, version)
                VALUES (?, ?, 'M12 rule', TRUE, 'CONFIGURED', FALSE, NULL, FALSE,
                        NOW(6), NOW(6), 0)
                """, ruleId, "M12RULE-" + RUN);
        jdbc.update("""
                INSERT INTO platform_grade_boundaries
                    (id, scoring_rule_id, grade_code, min_score, max_score, label,
                     sort_order, approved, created_at, updated_at)
                VALUES (?, ?, 'C', 0, 100, 'C', 0, TRUE, NOW(6), NOW(6))
                """, UUID.randomUUID().toString(), ruleId);
        jdbc.update("UPDATE platform_categories SET weight_percentage = 50 WHERE id IN (?, ?)",
                cat1, cat2);

        String jobId = createAcceptedJob(branch, seeded.versionId());
        insertScoredAssessment(jobId, seeded.item1VersionId(), seeded.item1Code(), 100);
        insertScoredAssessment(jobId, seeded.item2VersionId(), seeded.item2Code(), 0);

        // Live rows change after the pin: weights 90/10 and grade A.
        jdbc.update("UPDATE platform_categories SET weight_percentage = 90 WHERE id = ?", cat1);
        jdbc.update("UPDATE platform_categories SET weight_percentage = 10 WHERE id = ?", cat2);
        jdbc.update("UPDATE platform_grade_boundaries SET grade_code = 'A' WHERE scoring_rule_id = ?",
                ruleId);

        SummaryDto summary = technicianInspection.summary(technician(branch), jobId);
        assertEquals(50, summary.score(),
                "the score uses the pinned 50/50 weights, not the live 90/10");
        assertEquals("C", summary.gradeCode(),
                "the grade uses the pinned boundaries, not the live A boundary");
    }

    @Test
    void syncMutationWithAnotherPinHashIsRejectedAndRetained() {
        Seeded seeded = seedPublishedTemplate();
        attachOptionField(seeded.item1VersionId());
        Branch branch = branch();
        String jobId = createAcceptedJob(branch, seeded.versionId());
        CurrentUser tech = technician(branch);
        String pinHash = technicianInspection.checklist(tech, jobId).pinned().snapshotHash();

        SyncMutation wrong = new SyncMutation("m112-wrong-" + RUN, seeded.item1Code(), null, 1L,
                "M12_RESULT", null, null, null, null, null,
                List.of(new IssueValueDto(FIELD_CODE, null, "OPT_A", null, null, null)),
                List.of(), "0000000000000000000000000000000000000000000000000000000000000000",
                null);
        SyncResult rejected = technicianInspection.sync(tech, jobId,
                new SyncRequest(1L, List.of(wrong)));
        assertTrue(rejected.applied().isEmpty(), "the mismatched op is never applied");
        assertEquals(1, rejected.conflicts().size(), "the mismatched op is reported as a conflict");
        assertEquals(0, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_assessments WHERE job_id = ?", Integer.class, jobId),
                "no assessment was written from the mismatched op");
        assertEquals(1, jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_sync_conflicts
                WHERE job_id = ? AND state = 'OPEN' AND item_code = ?
                """, Integer.class, jobId, seeded.item1Code()),
                "the op is retained in the conflict queue");

        SyncMutation ok = new SyncMutation("m112-ok-" + RUN, seeded.item1Code(), null, 2L,
                "M12_RESULT", null, null, null, null, null,
                List.of(new IssueValueDto(FIELD_CODE, null, "OPT_A", null, null, null)),
                List.of(), pinHash, null);
        SyncResult applied = technicianInspection.sync(tech, jobId,
                new SyncRequest(2L, List.of(ok)));
        assertEquals(1, applied.applied().size(), "the op carrying the job's pin hash applies");
    }

    @Test
    void concurrentFirstPinRepairKeepsTheWinner() {
        Seeded seeded = seedPublishedTemplate();
        Branch branch = branch();
        String jobId = createAcceptedJob(branch, seeded.versionId());
        String winnerJson = pinnedSnapshot(jobId);
        String winnerHash = pinnedHash(jobId);

        // A legacy job has no pin: the first read repairs it.
        jdbc.update("DELETE FROM platform_job_checklists WHERE job_id = ?", jobId);
        TechnicianStore.JobRow job = technicianStore.findJob(branch.workshopId(),
                branch.techId(), jobId).orElseThrow();
        var repaired = pinService.require(job);
        assertEquals(1, pinCount(jobId));
        assertEquals(sha256Hex(pinnedSnapshot(jobId)), repaired.snapshotHash());

        // A concurrent repair inserts the winner first: the loser's insert
        // hits the unique key and serves the winner, never overwriting it.
        jdbc.update("DELETE FROM platform_job_checklists WHERE job_id = ?", jobId);
        jdbc.update("""
                INSERT INTO platform_job_checklists
                    (id, job_id, template_version_id, snapshot_json, snapshot_hash, created_at)
                VALUES (?, ?, ?, ?, ?, NOW(6))
                """, UUID.randomUUID().toString(), jobId, seeded.versionId(), winnerJson,
                winnerHash);
        var loser = pinService.persistOrWinner(jobId, seeded.versionId(),
                "{\"schemaVersion\":3}", sha256Hex("{\"schemaVersion\":3}"));
        assertEquals(winnerHash, loser.snapshotHash(), "the loser re-reads the winner");
        assertEquals(winnerJson, pinnedSnapshot(jobId), "the winner is never overwritten");
        assertEquals(1, pinCount(jobId));
    }

    @Test
    void offlineReplayPinsFromTheCapturedVersionAfterRetirement() {
        Seeded seeded = seedPublishedTemplate();
        Branch branch = branch();
        CurrentUser tech = technician(branch);
        jdbc.update("""
                UPDATE workshops SET technician_create_jobs = TRUE
                WHERE id = UNHEX(REPLACE(?, '-', ''))
                """, branch.workshopId());
        jdbc.update("UPDATE platform_templates SET status = 'RETIRED' WHERE id = ?",
                seeded.templateId());

        // New online jobs on a retired template stay blocked (Q140 default).
        ApiCall blocked = () -> technicianInspection.createJob(tech,
                jobRequest(seeded.versionId()), "m112-blocked-" + UUID.randomUUID());
        assertThrows(ApiException.class, blocked::run);

        // The offline-created job replays its retained configuration and the
        // pin is built from the immutable captured version rows.
        var replayed = technicianInspection.createJob(tech, new CreateJobRequest(
                seeded.versionId(), "QA M1-12 Customer", "+971500000041",
                "qa-m112@test.local", jobRequest(seeded.versionId()).vehicleVin(), "Toyota",
                "Camry", 2024, "PLT-12", 1000, "KM", "AUTOMATIC", "PETROL", "en", null, null,
                true, null, true), "m112-replay-" + UUID.randomUUID());
        assertEquals(1, pinCount(replayed.id()));
        assertTrue(pinnedSnapshot(replayed.id()).contains(seeded.versionId()));
        assertTrue(pinnedSnapshot(replayed.id()).contains(seeded.item1VersionId()),
                "the pin freezes the captured version's item rows");
    }

    @Test
    void multiPointLabelsAreServedFromThePinWithTheDefaultFallback() {
        Seeded seeded = seedPublishedTemplate();
        Branch branch = branch();

        // One item with explicit labels, one multi-point item left unset.
        jdbc.update("""
                UPDATE platform_item_versions
                SET multi_point = TRUE, multi_point_labels_json = ?
                WHERE id = ?
                """, "[\"LEFT\",\"RIGHT\"]", seeded.item1VersionId());
        jdbc.update("""
                UPDATE platform_item_versions
                SET multi_point = TRUE, multi_point_labels_json = NULL
                WHERE id = ?
                """, seeded.item2VersionId());

        String jobId = createAcceptedJob(branch, seeded.versionId());
        CurrentUser tech = technician(branch);
        ChecklistDto pinned = technicianInspection.checklist(tech, jobId);
        assertEquals(List.of("LEFT", "RIGHT"),
                pointIndexes(pinned, seeded.item1VersionId()),
                "the configured labels are served, in order");
        assertEquals(List.of("FL", "FR", "RL", "RR"),
                pointIndexes(pinned, seeded.item2VersionId()),
                "an unset list keeps the historical default");

        // A live edit after the pin must not reach the job: the labels are
        // frozen with the item in the snapshot pin like every other config.
        jdbc.update("""
                UPDATE platform_item_versions SET multi_point_labels_json = ?
                WHERE id = ?
                """, "[\"A\",\"B\"]", seeded.item1VersionId());
        assertEquals(List.of("LEFT", "RIGHT"),
                pointIndexes(technicianInspection.checklist(tech, jobId),
                        seeded.item1VersionId()),
                "the pin keeps the labels it froze");
    }

    // ------------------------------------------------------------ helpers

    private interface ApiCall {
        Object run();
    }

    private void assertPinConflict(Supplier<Object> call) {
        ApiException exception = assertThrows(ApiException.class, call::get);
        assertEquals("SNAPSHOT_PIN_CONFLICT", exception.code());
        assertEquals(409, exception.status().value());
    }

    private int pinCount(String jobId) {        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_job_checklists WHERE job_id = ?",
                Integer.class, jobId);
        return count == null ? 0 : count;
    }

    private String pinnedSnapshot(String jobId) {
        return jdbc.queryForObject(
                "SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                String.class, jobId);
    }

    private String pinnedHash(String jobId) {
        return jdbc.queryForObject(
                "SELECT snapshot_hash FROM platform_job_checklists WHERE job_id = ?",
                String.class, jobId);
    }

    private List<String> pointIndexes(ChecklistDto checklist, String itemVersionId) {
        return checklist.items().stream()
                .filter(item -> item.itemVersionId().equals(itemVersionId))
                .findFirst().orElseThrow().multiPointIndexes();
    }

    private String categoryIdOf(String itemVersionId) {
        return jdbc.queryForObject("""
                SELECT i.category_id FROM platform_item_versions v
                JOIN platform_items i ON i.id = v.item_id WHERE v.id = ?
                """, String.class, itemVersionId);
    }

    private String servedNonDefaultLanguage() {
        return languageCatalog.languages().stream()
                .filter(lang -> !lang.equals(languageCatalog.defaultLanguage()))
                .findFirst()
                .orElseThrow(() -> new AssertionError(
                        "A non-default served language is required for the freeze test"));
    }

    private void insertItemLabelTranslation(String id, String itemVersionId, String lang,
                                            String body, String englishSource) {
        jdbc.update("""
                DELETE FROM content_translation
                WHERE entity_type = 'ITEM' AND entity_id = ? AND field_name = 'label' AND lang = ?
                """, itemVersionId, lang);
        jdbc.update("""
                INSERT INTO content_translation
                    (id, entity_type, entity_id, field_name, lang, body, origin, status,
                     source_lang, source_hash, created_at, updated_at)
                VALUES (?, 'ITEM', ?, 'label', ?, ?, 'AUTHORED', 'REVIEWED', 'en', ?,
                        NOW(6), NOW(6))
                """, id, itemVersionId, lang, body, contentTranslations.hash(englishSource));
    }

    private void insertScoredAssessment(String jobId, String itemVersionId, String itemCode,
                                        int score) {
        jdbc.update("""
                INSERT INTO platform_assessments
                    (id, job_id, item_version_id, item_code, result_code, severity_code, state,
                     server_revision, conflict_state, assessed_by, score, created_at,
                     updated_at, version)
                VALUES (?, ?, ?, ?, 'ATTENTION_RECOMMENDED', NULL, 'COMPLETE', 1, 'NONE', ?, ?,
                        NOW(6), NOW(6), 0)
                """, UUID.randomUUID().toString(), jobId, itemVersionId, itemCode,
                UUID.randomUUID().toString(), score);
    }

    private <T> T inLanguage(String lang, Supplier<T> action) {
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.setParameter("lang", lang);
        RequestContextHolder.setRequestAttributes(new ServletRequestAttributes(request));
        try {
            return action.get();
        } finally {
            RequestContextHolder.resetRequestAttributes();
        }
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
