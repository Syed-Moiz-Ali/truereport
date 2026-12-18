package com.truereport.compat;

import com.truereport.billing.EntitlementService;
import com.truereport.billing.SubscriptionService;
import com.truereport.masterdata.MasterContentService;
import com.truereport.masterdata.api.CategoryDto;
import com.truereport.masterdata.api.CategoryRequest;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.TechnicianStore;
import com.truereport.technician.api.TechnicianDtos.ChecklistDto;
import com.truereport.technician.api.TechnicianDtos.ChecklistItemDto;
import com.truereport.technician.api.TechnicianDtos.IssueFieldDto;
import com.truereport.tenancy.OrgBrandingService;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.api.OrgBrandingDtos.UpdateBrandingRequest;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * C5-01 compatibility regression pack (categories-items redesign §24/§26):
 * subscription states x white-label x master-data authoring, and the pinned
 * technician checklist as the offline snapshot boundary.
 *
 * <h2>Matrix - step -> test</h2>
 * <table border="1">
 *   <tr><th>§</th><th>Step</th><th>Where</th></tr>
 *   <tr><td>§24</td><td>Trial / active / grace / suspended states gate capabilities centrally via M3 entitlements</td>
 *       <td>NEW {@link #subscriptionStatesGateCentrallyAndLeaveBrandAndMasterDataAlone()}</td></tr>
 *   <tr><td>§24</td><td>Grace expiry blocks; trial expiry is the sweep's decision, not the gate's</td>
 *       <td>NEW same test + COVERED BY {@code SuspensionSweepTest}, {@code SuspensionSweepIntegrationTest}</td></tr>
 *   <tr><td>§24</td><td>Endpoint wiring of the gate (job create, publish, seats)</td>
 *       <td>COVERED BY {@code EntitlementEnforcementIntegrationTest}</td></tr>
 *   <tr><td>§24</td><td>White-label brand applied: persists, resolves, and never alters ids or master data</td>
 *       <td>NEW same test + COVERED BY {@code OrgBrandingApiIntegrationTest}, {@code BrandResolverTest}</td></tr>
 *   <tr><td>§24</td><td>White-label in rendered output (print/public/PDF) without changing the record</td>
 *       <td>COVERED BY {@code BrandedReportRenderTest}, {@code PublicBrandingApiIntegrationTest}</td></tr>
 *   <tr><td>§24</td><td>Master-data authoring stays available in every subscription state (no per-module check)</td>
 *       <td>NEW same test + COVERED BY {@code MasterContentCoverageTest}</td></tr>
 *   <tr><td>§24</td><td>Suspension keeps existing public links readable</td>
 *       <td>COVERED BY {@code SuspensionPublicLinkTest}</td></tr>
 *   <tr><td>§26</td><td>Snapshot carries fields, options, bands, evidence rules</td>
 *       <td>NEW {@link #pinnedChecklistFreezesLabelsAndCodesAgainstLaterMasterEdits()}</td></tr>
 *   <tr><td>§26</td><td>Localized labels frozen in the snapshot survive later master edits</td>
 *       <td>NEW same test</td></tr>
 *   <tr><td>§26</td><td>Language switches never renumber codes</td>
 *       <td>NEW same test</td></tr>
 *   <tr><td>§26</td><td>Offline create/assess/evidence - reconnect - sync</td>
 *       <td>COVERED BY client {@code offline/offline_job_replay_test.dart}</td></tr>
 *   <tr><td>§26</td><td>Conflict preserved and resolved</td>
 *       <td>COVERED BY client {@code sync/sync_service_drain_test.dart}, {@code sync/conflict_preservation_test.dart}</td></tr>
 *   <tr><td>§26</td><td>Rejected-but-retained replay</td>
 *       <td>COVERED BY client {@code offline/offline_job_replay_test.dart}</td></tr>
 *   <tr><td>§26</td><td>Storage quota / eviction</td>
 *       <td>COVERED BY client {@code offline/storage_lifecycle_test.dart}</td></tr>
 *   <tr><td>§26</td><td>Branch switch never wipes vs account change wipes</td>
 *       <td>COVERED BY client {@code offline/offline_scope_test.dart}</td></tr>
 * </table>
 *
 * <p>Runs on the real schema (shared dev database), every mutation inside the
 * rolled-back test transaction. Billing enforcement is enabled explicitly,
 * mirroring the M3 enforcement suite.</p>
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.billing.enforcement.enabled=true",
})
@Transactional
class CompatibilityRegressionTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired private OrganisationRepository organisations;
    @Autowired private SubscriptionService subscriptions;
    @Autowired private EntitlementService entitlements;
    @Autowired private OrgBrandingService branding;
    @Autowired private MasterContentService master;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private EntityManager entityManager;
    @Autowired private TechnicianInspectionService inspections;
    @Autowired private TechnicianStore store;
    @Autowired private RequestLanguageContext languageContext;
    @Autowired private PiiCipher pii;

    // ------------------------------------------------------------- helpers

    private static CurrentUser platformOwner() {
        return new CurrentUser(UUID.randomUUID(), "platform@test", "PLATFORM_OWNER", null, null);
    }

    private static CurrentUser orgOwner(UUID organisationId) {
        return new CurrentUser(UUID.randomUUID(), "owner@test", "ORG_OWNER", null, null,
                organisationId, "ORG", "ORG_OWNER", Set.of());
    }

    /**
     * Moves the organisation's subscription into one state of the §24 matrix.
     * TRIALING keeps a live trial (trial expiry is the sweep's decision);
     * PAST_DUE carries the grace deadline; SUSPENDED is the explicit block.
     */
    private void moveTo(String state) {
        String organisationId = orgId.toString();
        LocalDateTime now = LocalDateTime.now();
        // Flush pending JPA writes (trial start, brand) before raw JDBC, and
        // never clear() before flushing - clear would silently drop them.
        entityManager.flush();
        switch (state) {
            case "TRIALING" -> jdbc.update(
                    "UPDATE subscriptions SET status='TRIALING', trial_ends_at=?, grace_ends_at=NULL"
                            + " WHERE organisation_id=UUID_TO_BIN(?, 0)",
                    now.plusDays(7), organisationId);
            // A lapsed trial is NOT guessed by the gate: the sweep moves it to
            // PAST_DUE/SUSPENDED, so the check stays open until that happens.
            case "TRIAL_EXPIRED" -> jdbc.update(
                    "UPDATE subscriptions SET status='TRIALING', trial_ends_at=?, grace_ends_at=NULL"
                            + " WHERE organisation_id=UUID_TO_BIN(?, 0)",
                    now.minusDays(1), organisationId);
            case "ACTIVE" -> jdbc.update(
                    "UPDATE subscriptions SET status='ACTIVE', grace_ends_at=NULL"
                            + " WHERE organisation_id=UUID_TO_BIN(?, 0)", organisationId);
            case "GRACE" -> jdbc.update(
                    "UPDATE subscriptions SET status='PAST_DUE', grace_ends_at=?"
                            + " WHERE organisation_id=UUID_TO_BIN(?, 0)",
                    now.plusDays(3), organisationId);
            case "GRACE_EXPIRED" -> jdbc.update(
                    "UPDATE subscriptions SET status='PAST_DUE', grace_ends_at=?"
                            + " WHERE organisation_id=UUID_TO_BIN(?, 0)",
                    now.minusDays(1), organisationId);
            case "SUSPENDED" -> jdbc.update(
                    "UPDATE subscriptions SET status='SUSPENDED'"
                            + " WHERE organisation_id=UUID_TO_BIN(?, 0)", organisationId);
            default -> throw new IllegalArgumentException(state);
        }
        // Raw JDBC bypasses the persistence context: reload for the next read.
        entityManager.clear();
    }

    private ApiException publishFailure() {
        return assertThrows(ApiException.class, () -> entitlements.checkPublish(orgId));
    }

    private UUID orgId;

    // ----------------------------------------------------------- §24 tests

    @Test
    void subscriptionStatesGateCentrallyAndLeaveBrandAndMasterDataAlone() {
        Organisation org = organisations.saveAndFlush(
                new Organisation("C5 Compat Org " + RUN, "c5-compat-" + RUN));
        orgId = org.getId();
        subscriptions.startTrial(orgId);
        CurrentUser owner = orgOwner(orgId);
        branding.update(owner,
                new UpdateBrandingRequest("C5 Brand " + RUN, "#006C49", null, null), null);
        String brandName = "C5 Brand " + RUN;
        assertEquals(brandName, branding.branding(owner).brandName());

        record State(String name, boolean blocked) {
        }
        // Trial and active pass, grace passes while it runs, expired grace and
        // explicit suspension block (EntitlementService's documented rule).
        List<State> matrix = List.of(
                new State("TRIALING", false),
                new State("TRIAL_EXPIRED", false),
                new State("ACTIVE", false),
                new State("GRACE", false),
                new State("GRACE_EXPIRED", true),
                new State("SUSPENDED", true));
        List<UUID> createdIds = new java.util.ArrayList<>();

        for (State state : matrix) {
            moveTo(state.name());
            assertEquals(state.blocked(), entitlements.isSuspended(orgId),
                    "isSuspended for " + state.name());
            if (state.blocked()) {
                ApiException failure = publishFailure();
                assertEquals(HttpStatus.FORBIDDEN, failure.status());
                assertEquals("SUBSCRIPTION_SUSPENDED", failure.code());
            } else {
                assertDoesNotThrow(() -> entitlements.checkPublish(orgId), state.name());
            }

            // Master-data authoring is platform-scoped and centrally gated only:
            // no subscription state adds a per-module check, and the id is
            // server-generated.
            String code = "C5-" + state.name() + "-" + RUN;
            CategoryDto created = master.createCategory(platformOwner(),
                    new CategoryRequest(null, "C5 category " + state.name(), null, null, 0,
                            "DRAFT", code, null, null, null, null));
            assertNotNull(created.id(), state.name());
            createdIds.add(created.id());
            assertEquals("C5 category " + state.name(), master.category(created.id()).name(),
                    state.name());

            // White-label stays applied and untouched by the state or the write.
            assertEquals(brandName, branding.branding(owner).brandName(), state.name());
            assertEquals("#006C49", branding.branding(owner).effective().primaryColor(),
                    state.name());
        }

        // States never renumbered or overwrote earlier master rows: each
        // authoring created its own distinct, server-generated id.
        assertEquals(matrix.size(), createdIds.stream().distinct().count());
    }

    // ----------------------------------------------------------- §26 tests

    @Test
    void pinnedChecklistFreezesLabelsAndCodesAgainstLaterMasterEdits() {
        UUID workshop = UUID.randomUUID();
        CurrentUser technician = new CurrentUser(UUID.randomUUID(), "tech@test", "TECHNICIAN",
                workshop, null);
        String template = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String itemVersionId = jdbc.queryForObject("""
                SELECT ti.item_version_id FROM platform_template_items ti
                WHERE ti.template_version_id = ? AND ti.included = TRUE LIMIT 1
                """, String.class, template);
        String jobId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_phone,
                 vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                 odometer_value, odometer_unit, transmission, fuel_type, created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'IN_PROGRESS', 'NOT_SUBMITTED', 'UNPUBLISHED', ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """, jobId, workshop.toString(), "C5-" + jobId.substring(0, 8), template,
                technician.userId().toString(), pii.encrypt("Owner"),
                pii.encrypt("+971500000099"), pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"), technician.userId().toString());

        // A frozen Arabic label exists before the first read, so the pin really
        // carries it (the snapshot stores en + ar labels).
        jdbc.update("""
                INSERT INTO content_translation
                    (id, entity_type, entity_id, field_name, lang, body, origin, status,
                     source_lang, created_at, updated_at)
                VALUES (?, 'ITEM', ?, 'label', 'ar', ?, 'AUTHORED', 'REVIEWED', 'en',
                        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                ON DUPLICATE KEY UPDATE body = VALUES(body), status = 'REVIEWED',
                                        updated_at = CURRENT_TIMESTAMP
                """, UUID.randomUUID().toString(), itemVersionId, "C5 FROZEN AR");

        ChecklistDto before = inspections.checklist(technician, jobId);
        ChecklistItemDto pinnedBefore = before.items().stream()
                .filter(item -> item.itemVersionId().equals(itemVersionId))
                .findFirst().orElseThrow();
        String snapshotBefore = jdbc.queryForObject(
                "SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                String.class, jobId);
        assertNotNull(snapshotBefore);
        assertTrue(snapshotBefore.contains("\"issueFields\""), "carries issue fields");
        assertTrue(snapshotBefore.contains("\"evidenceRules\""), "carries evidence rules");
        assertTrue(snapshotBefore.contains("\"scoreBands\""), "carries score bands");
        assertTrue(snapshotBefore.contains("\"measurementBands\""), "carries bands");
        assertTrue(snapshotBefore.contains("\"resultOptionsJson\""), "carries result options");

        // A later master edit: source label and the Arabic translation change.
        jdbc.update("UPDATE platform_item_versions SET label = ? WHERE id = ?",
                "C5 EDITED EN", itemVersionId);
        jdbc.update("""
                UPDATE content_translation SET body = ?, updated_at = CURRENT_TIMESTAMP
                WHERE entity_type = 'ITEM' AND entity_id = ? AND field_name = 'label' AND lang = 'ar'
                """, "C5 EDITED AR", itemVersionId);

        ChecklistDto after = inspections.checklist(technician, jobId);
        ChecklistItemDto pinnedAfter = after.items().stream()
                .filter(item -> item.itemVersionId().equals(itemVersionId))
                .findFirst().orElseThrow();

        // The pin is the snapshot, byte for byte: master edits never leak in.
        assertEquals(snapshotBefore, jdbc.queryForObject(
                "SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                String.class, jobId));
        assertEquals(before.pinned().snapshotHash(), after.pinned().snapshotHash());
        assertEquals(pinnedBefore.labelEn(), pinnedAfter.labelEn());
        assertEquals(pinnedBefore.labelAr(), pinnedAfter.labelAr());
        assertEquals("C5 FROZEN AR", pinnedAfter.labelAr());

        // Non-tautology: the live master DID change - the pin just ignores it.
        assertEquals("C5 EDITED EN", store.items(template).stream()
                .filter(item -> item.itemVersionId().equals(itemVersionId))
                .findFirst().orElseThrow().labelEn());

        // Language switch (ar) re-reads through the same pinned payload: every
        // code stays identical, nothing renumbers.
        assertEquals("ar", languageContext.resolve("ar"), "ar is a supported language");
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.setParameter("lang", "ar");
        RequestContextHolder.setRequestAttributes(new ServletRequestAttributes(request));
        ChecklistDto arabic;
        try {
            arabic = inspections.checklist(technician, jobId);
        } finally {
            RequestContextHolder.resetRequestAttributes();
        }
        ChecklistItemDto pinnedArabic = arabic.items().stream()
                .filter(item -> item.itemVersionId().equals(itemVersionId))
                .findFirst().orElseThrow();
        assertEquals(pinnedBefore.itemCode(), pinnedArabic.itemCode());
        assertEquals(pinnedBefore.categoryCode(), pinnedArabic.categoryCode());
        assertEquals(pinnedBefore.resultOptions(), pinnedArabic.resultOptions());
        assertEquals(pinnedBefore.scoreBands().stream().map(b -> b.resultCode()).toList(),
                pinnedArabic.scoreBands().stream().map(b -> b.resultCode()).toList());
        assertEquals(pinnedBefore.evidenceRules().stream().map(r -> r.resultCode()).toList(),
                pinnedArabic.evidenceRules().stream().map(r -> r.resultCode()).toList());
        assertEquals(pinnedBefore.issueFields().stream().map(IssueFieldDto::fieldCode).toList(),
                pinnedArabic.issueFields().stream().map(IssueFieldDto::fieldCode).toList());
        assertEquals(pinnedBefore.measurementBands().stream()
                        .map(b -> b.fieldCode() + ":" + b.unitCode() + ":" + b.resultCode())
                        .toList(),
                pinnedArabic.measurementBands().stream()
                        .map(b -> b.fieldCode() + ":" + b.unitCode() + ":" + b.resultCode())
                        .toList());
        assertEquals(before.pinned().snapshotHash(), arabic.pinned().snapshotHash(),
                "a language switch never re-pins");
    }
}
