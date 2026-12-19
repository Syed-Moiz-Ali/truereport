package com.truereport.compat;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.inspections.InspectionFinalSnapshot;
import com.truereport.inspections.InspectionFinalSnapshotRepository;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.masterdata.config.OptionSetRepository;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueUpdateRequest;
import com.truereport.masterdata.config.PlatformOptionSetService;
import com.truereport.reports.ReportService;
import com.truereport.reports.ReportSnapshotBuilder;
import com.truereport.reports.api.ReportAdminDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentTranslationService;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.TechnicianStore;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistItemDto;
import com.truereport.technician.api.TechnicianDtos.IssueFieldDto;
import com.truereport.technician.api.TechnicianDtos.OptionDto;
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
import java.util.Arrays;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * O4-01 snapshot/historical regression pack (option sets redesign §11/§20/§23):
 * stored answers keep displaying correctly after the option value they
 * reference is renamed, retired or re-translated, and the pinned snapshot is
 * byte-identical (content hash unchanged) across every edit.
 *
 * <h2>Matrix - step -&gt; test</h2>
 * <table border="1">
 *   <tr><th>§</th><th>Step</th><th>Where</th></tr>
 *   <tr><td>§20</td><td>Rename applies to future snapshots only; a pinned answer keeps its label (en)</td>
 *       <td>NEW {@link #pinnedChecklistKeepsStoredAnswerLabelsAcrossRenameAndTranslationChange()}</td></tr>
 *   <tr><td>§15</td><td>Localized label re-reads current translations (ar) but never mixes a new
 *       translation with an old source (source-hash serving rule)</td>
 *       <td>NEW same test</td></tr>
 *   <tr><td>§15</td><td>Set-level translation change does not touch the pin</td>
 *       <td>NEW same test</td></tr>
 *   <tr><td>§11</td><td>Retire with replacement rewrites future links only; historical answer code
 *       and pin untouched; report projection still resolves the label</td>
 *       <td>NEW {@link #retiredValueStaysInPinnedHistoryWhileFutureLinksMoveToReplacement()}</td></tr>
 *   <tr><td>§7</td><td>Codes immutable after first use: the update DTO cannot carry a code and a
 *       rename keeps the code stored answers key on</td>
 *       <td>NEW {@link #optionValueCodeIsImmutableAfterFirstUse()}</td></tr>
 *   <tr><td>§20</td><td>Legacy snapshot JSON read path serves the stored report byte-identically
 *       after a rename (frozen {@code LegacyReportService})</td>
 *       <td>NEW {@link #legacySnapshotJsonStaysByteIdenticalAfterOptionRename()}</td></tr>
 *   <tr><td>§20</td><td>Clean platform snapshot read path serves the stored report
 *       byte-identically after a rename ({@code platform_report_versions})</td>
 *       <td>NEW {@link #cleanPlatformReportSnapshotStaysByteIdenticalAfterOptionRename()}</td></tr>
 * </table>
 *
 * <p>Runs on the real schema (shared dev database), every mutation inside the
 * rolled-back test transaction. No product code is changed by this pack.</p>
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
@Transactional
class OptionSnapshotRegressionTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ACTOR = UUID.randomUUID().toString();
    private static final String FIELD_CODE = "O401F" + RUN;

    @Autowired private JdbcTemplate jdbc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private TechnicianInspectionService inspections;
    @Autowired private TechnicianStore store;
    @Autowired private OptionSetRepository optionSets;
    @Autowired private PlatformOptionSetService optionService;
    @Autowired private ContentTranslationService contentTranslations;
    @Autowired private RequestLanguageContext languageContext;
    @Autowired private PlatformJobStore platformJobs;
    @Autowired private ReportService reportService;
    @Autowired private ReportSnapshotBuilder snapshotBuilder;
    @Autowired private InspectionFinalSnapshotRepository finalSnapshots;
    @Autowired private PiiCipher pii;

    private final UUID workshopId = UUID.randomUUID();
    private final UUID technicianId = UUID.randomUUID();

    // ------------------------------------------------------- pinned history

    @Test
    void pinnedChecklistKeepsStoredAnswerLabelsAcrossRenameAndTranslationChange() {
        Fixture fx = seedChecklistFixture("Keep original", "احتفظ");
        CurrentUser technician = technician();

        ChecklistDto pinned = inspections.checklist(technician, fx.jobId());
        String snapshotBefore = pinnedSnapshot(fx.jobId());
        String hashBefore = pinned.pinned().snapshotHash();
        assertEquals(sha256Hex(snapshotBefore), hashBefore,
                "the served hash is the content hash of the pinned bytes");
        OptionDto optionBefore = option(pinned, fx, "KEEP");
        assertEquals("Keep original", optionBefore.labelEn());
        assertEquals("احتفظ", optionBefore.labelAr(), "ar label is frozen into the pin");

        String assessmentId = insertAssessment(fx, "KEEP");

        // (a) Translation-only edit (English source unchanged): the pinned
        // translation is served - M1-12 freezes it at pin time - while codes
        // and the pin never move.
        contentTranslations.write("OPTION_VALUE", fx.keepId(), "label", "ar",
                "احتفظ الجديد", ACTOR);
        ChecklistDto arAfterTranslation = checklistIn("ar", technician, fx.jobId());
        OptionDto arOption = option(arAfterTranslation, fx, "KEEP");
        assertEquals("احتفظ", arOption.label(),
                "the pinned translation is served, not the current one");
        assertEquals("احتفظ", arOption.labelAr(), "the frozen ar field stays the pin");
        assertEquals("KEEP", arOption.code());
        assertEquals(snapshotBefore, pinnedSnapshot(fx.jobId()));
        assertEquals(hashBefore, arAfterTranslation.pinned().snapshotHash());
        // Non-tautology: live resolution does see the new translation.
        assertEquals("احتفظ الجديد",
                contentTranslations.resolve("OPTION_VALUE", fx.keepId(), "label", "ar",
                        "Keep original"),
                "the live translation DID change - the pin just ignores it");

        // (b) The English source label is renamed. The pin wins for en and the
        // frozen ar translation stays exactly as pinned (it is not re-checked
        // against the renamed source: the pin is the executed configuration).
        renameOption(fx, "Keep renamed");
        ChecklistDto afterRename = inspections.checklist(technician, fx.jobId());
        OptionDto renamed = option(afterRename, fx, "KEEP");
        assertEquals("Keep original", renamed.labelEn(), "the snapshot label wins");
        assertEquals("احتفظ", renamed.labelAr(), "the frozen ar label stays the pin");
        assertEquals("KEEP", renamed.code());
        assertEquals(assessmentId, item(afterRename, fx.itemCode()).assessment().id());
        assertEquals("O4 field " + RUN + ": Keep original.",
                item(afterRename, fx.itemCode()).assessment().reportLine(),
                "the stored answer renders through the pinned option, not live master");

        // Non-tautology: the live master DID change - the pin just ignores it.
        assertEquals("Keep renamed", optionSets.findValue(fx.keepId()).orElseThrow().labelEn());
        assertTrue(store.options(fx.fieldId(), fx.setId()).stream()
                .anyMatch(value -> "KEEP".equals(value.code())
                        && "Keep renamed".equals(value.labelEn())));

        // A job pinned after the rename gets the new label: renames apply to
        // future snapshots only.
        String futureJob = insertPlatformJob(firstTemplateVersionId(), workshopId, technicianId);
        ChecklistDto futurePin = inspections.checklist(technician, futureJob);
        assertEquals("Keep renamed", option(futurePin, fx, "KEEP").labelEn());

        ChecklistDto arAfterRename = checklistIn("ar", technician, fx.jobId());
        assertEquals("احتفظ", option(arAfterRename, fx, "KEEP").label(),
                "the frozen translation is served as pinned");
        assertEquals("O4 field " + RUN + ": احتفظ.",
                item(arAfterRename, fx.itemCode()).assessment().reportLine(),
                "the report line composes the pinned ar label, not the live source");

        // (c) Set-level translation change: the pin carries no set name, so the
        // admin read shows the new translation while the pin stays identical.
        contentTranslations.write("OPTION_SET", fx.setId(), "name", "ar", "مجموعة محدثة", ACTOR);
        assertEquals("مجموعة محدثة", optionService.get(fx.setId(), platformOwner()).nameAr());
        assertEquals(snapshotBefore, pinnedSnapshot(fx.jobId()));
        assertEquals(hashBefore,
                inspections.checklist(technician, fx.jobId()).pinned().snapshotHash());
    }

    @Test
    void retiredValueStaysInPinnedHistoryWhileFutureLinksMoveToReplacement() {
        Fixture fx = seedChecklistFixture("Keep original", "احتفظ");
        CurrentUser technician = technician();
        inspections.checklist(technician, fx.jobId());
        String snapshotBefore = pinnedSnapshot(fx.jobId());
        String assessmentId = insertAssessment(fx, "KEEP");

        // In use -> the server is the only in-use authority and demands a
        // replacement before retiring.
        ApiException inUse = assertThrows(ApiException.class, () -> optionService
                .retireValue(platformOwner(), fx.setId(), fx.keepId(), null, null));
        assertEquals("OPTION_IN_USE", inUse.code());

        optionService.retireValue(platformOwner(), fx.setId(), fx.keepId(), "ALT", null);

        // Future links moved, the retired row was kept (soft retirement).
        assertEquals(List.of(fx.altId()), jdbc.queryForList(
                "SELECT option_value_id FROM platform_issue_field_options WHERE issue_field_id = ?",
                String.class, fx.fieldId()));
        assertEquals("RETIRED", jdbc.queryForObject(
                "SELECT status FROM platform_option_values WHERE id = ?",
                String.class, fx.keepId()));

        // The stored answer keeps its code and the pin is byte-identical.
        assertEquals("KEEP", jdbc.queryForObject(
                "SELECT option_value_code FROM platform_assessment_issue_values"
                        + " WHERE assessment_id = ?", String.class, assessmentId));
        assertEquals(snapshotBefore, pinnedSnapshot(fx.jobId()));
        ChecklistDto after = inspections.checklist(technician, fx.jobId());
        assertEquals(snapshotBefore, pinnedSnapshot(fx.jobId()));
        assertEquals("Keep original", option(after, fx, "KEEP").labelEn(),
                "the pinned snapshot still carries the retired value");
        assertEquals("O4 field " + RUN + ": Keep original.",
                item(after, fx.itemCode()).assessment().reportLine());

        // The report projection still resolves the retired value's label.
        assertTrue(platformJobs.reportIssueValues(fx.jobId()).stream()
                .anyMatch(value -> "KEEP".equals(value.optionValueCode())
                        && "Keep original".equals(value.optionLabelEn())));

        // New work no longer sees it in the live catalogue.
        assertTrue(store.options(fx.fieldId(), fx.setId()).stream()
                .noneMatch(value -> "KEEP".equals(value.code())));
    }

    @Test
    void optionValueCodeIsImmutableAfterFirstUse() {
        // Structural guard: the update DTO has no code component at all.
        assertTrue(Arrays.stream(OptionValueUpdateRequest.class.getRecordComponents())
                        .noneMatch(component -> "code".equals(component.getName())),
                "a rename must not be able to carry a new code: stored answers key on it");

        OptionFixture options = seedOptionSet("Keep original", "احتفظ");
        optionService.updateValue(platformOwner(), options.setId(), options.keepId(),
                new OptionValueUpdateRequest(
                        "Keep renamed", null, null, null, null, null, null, null),
                null);

        assertEquals("KEEP", jdbc.queryForObject(
                "SELECT code FROM platform_option_values WHERE id = ?",
                String.class, options.keepId()));
        assertEquals(options.keepId(),
                optionSets.findValueByCode(options.setId(), "KEEP").orElseThrow().id(),
                "the code a stored answer references still resolves after the rename");
    }

    // ------------------------------------------------------ report read paths

    @Test
    void legacySnapshotJsonStaysByteIdenticalAfterOptionRename() throws Exception {
        OptionFixture options = seedOptionSet("Keep original", "احتفظ");
        UUID workshop = workshopAId();
        UUID jobId = UUID.randomUUID();
        insertLegacyJob(workshop, jobId, userId("admin.a@truereport.test"));
        String finalJson = finalSnapshotJson("Keep original");
        finalSnapshots.save(new InspectionFinalSnapshot(workshop, jobId, finalJson,
                sha256Bytes(finalJson)));

        CurrentUser admin = workshopAdmin(workshop);
        ReportAdminDto before = reportService.adminForJob(admin, jobId);
        String contentBefore = objectMapper.writeValueAsString(before.content());
        String hashBefore = before.snapshotHash();
        String storedJson = legacyStored(jobId, "v.snapshot_json");
        assertEquals(hashBefore,
                legacyStored(jobId, "HEX(v.snapshot_hash)").toLowerCase(java.util.Locale.ROOT));
        assertEquals("O4 field: Keep original", keyFindingNote(before));

        renameOption(options, "Keep renamed");

        ReportAdminDto after = reportService.adminForJob(admin, jobId);
        assertEquals(hashBefore, after.snapshotHash(), "legacy snapshot hash is unchanged");
        assertEquals(contentBefore, objectMapper.writeValueAsString(after.content()),
                "legacy snapshot JSON is served byte-identically");
        assertEquals(storedJson, legacyStored(jobId, "v.snapshot_json"));
        assertEquals("O4 field: Keep original", keyFindingNote(after));
    }

    @Test
    void cleanPlatformReportSnapshotStaysByteIdenticalAfterOptionRename() throws Exception {
        OptionFixture options = seedOptionSet("Keep original", "احتفظ");
        UUID workshop = workshopAId();
        String jobId = insertPlatformJob(firstTemplateVersionId(), workshop, UUID.randomUUID());
        String snapshotJson = reportSnapshotJson("Keep original");
        platformJobs.insertReportVersion(jobId, 1, snapshotJson, sha256Hex(snapshotJson), ACTOR);

        CurrentUser admin = workshopAdmin(workshop);
        ReportAdminDto before = reportService.adminForJob(admin, UUID.fromString(jobId));
        String contentBefore = objectMapper.writeValueAsString(before.content());
        String hashBefore = before.snapshotHash();
        assertEquals("O4 field: Keep original", keyFindingNote(before));

        renameOption(options, "Keep renamed");

        ReportAdminDto after = reportService.adminForJob(admin, UUID.fromString(jobId));
        assertEquals(hashBefore, after.snapshotHash(), "platform snapshot hash is unchanged");
        assertEquals(contentBefore, objectMapper.writeValueAsString(after.content()),
                "platform snapshot JSON is served byte-identically");
        assertEquals("O4 field: Keep original", keyFindingNote(after));
        assertEquals(snapshotJson,
                platformJobs.latestReportVersion(jobId).orElseThrow().snapshotJson());
        assertEquals(hashBefore,
                platformJobs.latestReportVersion(jobId).orElseThrow().snapshotHash());
    }

    /** One stored legacy report-version column for a job (v.snapshot_json or HEX(v.snapshot_hash)). */
    private String legacyStored(UUID jobId, String column) {
        return jdbc.queryForObject("""
                SELECT %s FROM report_versions v JOIN reports r ON r.id = v.report_id
                WHERE r.job_id = UNHEX(REPLACE(?, '-', ''))
                """.formatted(column), String.class, jobId.toString());
    }

    // ---------------------------------------------------------------- helpers

    private record OptionFixture(String setId, String keepId, String altId) {
    }

    private record Fixture(String jobId, String itemVersionId, String itemCode,
                           String fieldId, String setId, String keepId, String altId) {
    }

    private Fixture seedChecklistFixture(String labelEn, String labelAr) {
        String templateVersionId = firstTemplateVersionId();
        String itemVersionId = firstIncludedItemVersionId(templateVersionId);
        String itemCode = jdbc.queryForObject("""
                SELECT i.stable_code FROM platform_item_versions v
                JOIN platform_items i ON i.id = v.item_id WHERE v.id = ?
                """, String.class, itemVersionId);
        OptionFixture options = seedOptionSet(labelEn, labelAr);
        String fieldId = attachField(itemVersionId, options);
        String jobId = insertPlatformJob(templateVersionId, workshopId, technicianId);
        return new Fixture(jobId, itemVersionId, itemCode, fieldId,
                options.setId(), options.keepId(), options.altId());
    }

    private OptionFixture seedOptionSet(String labelEn, String labelAr) {
        OptionSetDto set = optionSets.insert("O401SET" + RUN, "O401 set " + RUN,
                null, 0, "ACTIVE", "BUSINESS", null, null);
        OptionValueDto keep = optionSets.insertValue(set.id(), "KEEP", labelEn,
                "option.o401.keep", null, 1, null, "ACTIVE");
        OptionValueDto alt = optionSets.insertValue(set.id(), "ALT", "Alternate",
                "option.o401.alt", null, 2, null, "ACTIVE");
        contentTranslations.write("OPTION_VALUE", keep.id(), "label", "ar", labelAr, ACTOR);
        return new OptionFixture(set.id(), keep.id(), alt.id());
    }

    private String attachField(String itemVersionId, OptionFixture options) {
        String fieldId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_issue_fields
                    (id, item_version_id, field_code, label, input_type, option_set_id,
                     is_required, decimal_places, allow_multiple, allow_free_text, sort_order,
                     created_at, updated_at)
                VALUES (?, ?, ?, ?, 'SELECT', ?, FALSE, 0, FALSE, FALSE, 900, NOW(6), NOW(6))
                """, fieldId, itemVersionId, FIELD_CODE, "O4 field " + RUN, options.setId());
        for (String valueId : List.of(options.keepId(), options.altId())) {
            jdbc.update("""
                    INSERT INTO platform_issue_field_options
                        (id, issue_field_id, option_value_id)
                    VALUES (?, ?, ?)
                    """, UUID.randomUUID().toString(), fieldId, valueId);
        }
        return fieldId;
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
                """, jobId, workshop.toString(), "O401-" + jobId.substring(0, 8),
                templateVersionId, technician.toString(), pii.encrypt("Owner"),
                pii.encrypt("+971500000099"), pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"), technician.toString());
        return jobId;
    }

    private void insertLegacyJob(UUID workshop, UUID jobId, UUID creator) {
        // The legacy job tables carry FKs to the retired reference model; the
        // template link is fixture-only, exactly like HybridParityTest. The
        // toggle is session-scoped and always restored on the same connection.
        jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
        try {
            jdbc.update("""
                    INSERT INTO inspection_jobs
                        (id, workshop_id, reference, status, template_version_id, created_by,
                         customer_name, vehicle_make, vehicle_model, scope, created_at,
                         updated_at, version)
                    VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), ?,
                            'FINALIZED', UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                            'Owner', 'Toyota', 'Yaris', 'FULL', UTC_TIMESTAMP(6),
                            UTC_TIMESTAMP(6), 0)
                    """, jobId.toString(), workshop.toString(), "O401L-" + RUN,
                    UUID.randomUUID().toString(), creator.toString());
        } finally {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
        }
    }

    private String insertAssessment(Fixture fx, String optionCode) {
        String assessmentId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_assessments
                    (id, job_id, item_version_id, item_code, result_code, severity_code, state,
                     server_revision, conflict_state, assessed_by, created_at, updated_at, version)
                VALUES (?, ?, ?, ?, 'DEFECT_FOUND', 'MINOR', 'COMPLETE', 1, 'NONE', ?,
                        NOW(6), NOW(6), 0)
                """, assessmentId, fx.jobId(), fx.itemVersionId(), fx.itemCode(), ACTOR);
        jdbc.update("""
                INSERT INTO platform_assessment_issue_values
                    (id, assessment_id, field_code, value_index, option_value_code, sort_order)
                VALUES (?, ?, ?, NULL, ?, 0)
                """, UUID.randomUUID().toString(), assessmentId, FIELD_CODE, optionCode);
        return assessmentId;
    }

    private void renameOption(Fixture fx, String label) {
        renameOption(new OptionFixture(fx.setId(), fx.keepId(), fx.altId()), label);
    }

    private void renameOption(OptionFixture options, String label) {
        optionService.updateValue(platformOwner(), options.setId(), options.keepId(),
                new OptionValueUpdateRequest(label, null, null, null, null, null, null, null),
                null);
    }

    private String pinnedSnapshot(String jobId) {
        return jdbc.queryForObject(
                "SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                String.class, jobId);
    }

    private ChecklistDto checklistIn(String lang, CurrentUser caller, String jobId) {
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.setParameter("lang", lang);
        RequestContextHolder.setRequestAttributes(new ServletRequestAttributes(request));
        try {
            assertEquals(lang, languageContext.resolve(lang), lang + " must be supported");
            return inspections.checklist(caller, jobId);
        } finally {
            RequestContextHolder.resetRequestAttributes();
        }
    }

    private String finalSnapshotJson(String optionLabel) {
        return """
                {"reference":"RPT-O401-%s","language":"en","finalizedAt":"2026-12-13T10:00:00Z",
                 "vehicleMake":"Toyota","vehicleModel":"Yaris","vehicleYear":2022,
                 "vehicleVin":"9BWZZZ377VT123456","odometerValue":100,"odometerUnit":"KM",
                 "vehicleType":"SEDAN","transmission":"AUTOMATIC","fuelType":"PETROL",
                 "scope":"FULL","templateVersionNo":1,"workshopName":"Workshop A",
                 "technicianName":"Tech A",
                 "items":[{"item":{"stableCode":"O401-ITM","labelEn":"Brake pedal",
                                    "categoryLabelEn":"Brakes","safetyCritical":false},
                           "assessment":{"resultCode":"DEFECT_FOUND","severityCode":"MINOR",
                                         "generatedNote":"O4 field: %s"},"evidence":[]}]}
                """.formatted(RUN, optionLabel);
    }

    private String reportSnapshotJson(String optionLabel) throws Exception {
        return objectMapper.writeValueAsString(snapshotBuilder.build(
                objectMapper.readTree(finalSnapshotJson(optionLabel)), "final-hash"));
    }

    private String firstTemplateVersionId() {
        return jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
    }

    /** First item the pinned checklist actually serves (same joins as TechnicianStore). */
    private String firstIncludedItemVersionId(String templateVersionId) {
        return jdbc.queryForObject("""
                SELECT ti.item_version_id
                FROM platform_template_items ti
                JOIN platform_item_versions v ON v.id = ti.item_version_id
                JOIN platform_items i ON i.id = v.item_id
                JOIN platform_categories c ON c.id = i.category_id
                LEFT JOIN platform_template_categories ptc
                       ON ptc.template_version_id = ti.template_version_id
                      AND ptc.category_id = c.id
                WHERE ti.template_version_id = ? AND ti.included = TRUE
                  AND (ptc.id IS NULL OR ptc.included = TRUE)
                ORDER BY ti.sort_order, i.stable_code LIMIT 1
                """, String.class, templateVersionId);
    }

    private UUID workshopAId() {
        return UUID.fromString(dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class)));
    }

    private UUID userId(String email) {
        return UUID.fromString(dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM users WHERE email = ?", String.class, email)));
    }

    private static String dashed(String hex) {
        return hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-"
                + hex.substring(12, 16) + "-" + hex.substring(16, 20) + "-"
                + hex.substring(20);
    }

    private CurrentUser technician() {
        return new CurrentUser(technicianId, "o401-tech@test", "TECHNICIAN", workshopId, null);
    }

    private static CurrentUser platformOwner() {
        return new CurrentUser(UUID.randomUUID(), "platform@test", "PLATFORM_OWNER", null, null);
    }

    private CurrentUser workshopAdmin(UUID workshop) {
        UUID adminId = userId("admin.a@truereport.test");
        return new CurrentUser(adminId, "admin.a@truereport.test", "WORKSHOP_ADMIN", workshop,
                null);
    }

    private static ChecklistItemDto item(ChecklistDto checklist, String itemCode) {
        return checklist.items().stream()
                .filter(item -> itemCode.equals(item.itemCode()))
                .findFirst().orElseThrow();
    }

    private OptionDto option(ChecklistDto checklist, Fixture fx, String code) {
        IssueFieldDto field = item(checklist, fx.itemCode()).issueFields().stream()
                .filter(candidate -> FIELD_CODE.equals(candidate.fieldCode()))
                .findFirst().orElseThrow();
        return field.options().stream()
                .filter(candidate -> code.equals(candidate.code()))
                .findFirst().orElseThrow();
    }

    private static String keyFindingNote(ReportAdminDto dto) {
        return dto.content().keyFindings().get(0).generatedNote();
    }

    private static byte[] sha256Bytes(String value) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8));
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    private static String sha256Hex(String value) {
        return HexFormat.of().formatHex(sha256Bytes(value));
    }
}
