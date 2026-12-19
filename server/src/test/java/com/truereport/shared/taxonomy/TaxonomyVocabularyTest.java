package com.truereport.shared.taxonomy;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M2-02 vocabulary freeze (module §C.6/§G.7): canonical status sets are
 * harvested from the schema CHECK constraints and the central service
 * status sets actually present in server code at implementation time —
 * not invented. The client domain mirror must equal the same lists
 * (see taxonomy_mirror_test.dart in packages/auth).
 *
 * Harvest notes:
 * - Job: platform_jobs.status CHECK as amended by V153 (10 values).
 *   Legacy InspectionJob READY_TO_FINALIZE/FINALIZED are NOT canonical
 *   (legacy path only, retired M2-05). COMPLETED is never a job status
 *   server-side (it is platform_jobs.assessment_state) — hence removed
 *   from the client bucket (X-G2).
 * - Template: union of platform_templates (ACTIVE, RETIRED; V100) and
 *   platform_template_versions (DRAFT, PENDING_APPROVAL, PUBLISHED,
 *   RETIRED; V100).
 * - Report: report_generation_jobs (QUEUED, GENERATING, READY, FAILED;
 *   V10) plus document-axis PENDING (platform_report_documents; V105).
 * - Link: platform_public_links (PENDING, ACTIVE, REVOKED; V105) plus
 *   legacy public_share_links PENDING_CONSENT (V10).
 * - Delivery: values assigned in DeliveryRequestEntity/DeliveryAttempt
 *   code (QUEUED, SENT, DELIVERED, FAILED, RETRY_PENDING, DEAD_LETTER).
 *   SENDING exists only in the delivery_attempts CHECK and is assigned
 *   by no code path (markSending assigns QUEUED) — not canonical.
 */
class TaxonomyVocabularyTest {

    @Test
    void jobStatusesMatchPlatformJobsCheck() {
        assertEquals(
                List.of("DRAFT", "SCHEDULED", "ASSIGNED", "IN_PROGRESS", "PENDING_REVIEW",
                        "APPROVED", "PUBLISHED", "REJECTED", "CANCELLED", "CLOSED"),
                List.copyOf(JobStatuses.ALL));
        assertFalse(JobStatuses.ALL.contains("COMPLETED"));
        assertFalse(JobStatuses.ALL.contains("READY_TO_FINALIZE"));
        assertFalse(JobStatuses.ALL.contains("FINALIZED"));
        assertFalse(JobStatuses.ALL.contains("DECLINED"));
    }

    @Test
    void openJobStatusesAreTheInFlightSubsetOfAll() {
        assertEquals(
                List.of("DRAFT", "SCHEDULED", "ASSIGNED", "IN_PROGRESS", "PENDING_REVIEW"),
                List.copyOf(JobStatuses.OPEN));
        assertTrue(JobStatuses.ALL.containsAll(JobStatuses.OPEN), "OPEN never invents a status");
        assertFalse(JobStatuses.OPEN.contains("CLOSED"));
        assertFalse(JobStatuses.OPEN.contains("CANCELLED"));
    }

    @Test
    void templateStatusesMatchTemplateAndVersionChecks() {
        assertEquals(
                Set.of("ACTIVE", "DRAFT", "PENDING_APPROVAL", "PUBLISHED", "RETIRED"),
                Set.copyOf(TemplateStatuses.ALL));
    }

    @Test
    void reportStatusesMatchGenerationJobAndDocumentAxes() {
        assertEquals(
                Set.of("QUEUED", "GENERATING", "READY", "FAILED", "PENDING"),
                Set.copyOf(ReportStatuses.ALL));
    }

    @Test
    void linkStatusesMatchCleanAndLegacyLinkChecks() {
        assertEquals(
                Set.of("PENDING", "PENDING_CONSENT", "ACTIVE", "REVOKED"),
                Set.copyOf(LinkStatuses.ALL));
    }

    @Test
    void deliveryStatusesMatchCodeAssignedValues() {
        assertEquals(
                Set.of("QUEUED", "SENT", "DELIVERED", "FAILED", "RETRY_PENDING", "DEAD_LETTER"),
                Set.copyOf(DeliveryStatuses.ALL));
        assertFalse(DeliveryStatuses.ALL.contains("SENDING"));
    }

    @Test
    void individualConstantsCarryTheirLiteralValues() {
        assertEquals("PENDING_REVIEW", JobStatuses.PENDING_REVIEW);
        assertEquals("PENDING_APPROVAL", TemplateStatuses.PENDING_APPROVAL);
        assertEquals("GENERATING", ReportStatuses.GENERATING);
        assertEquals("REVOKED", LinkStatuses.REVOKED);
        assertEquals("DEAD_LETTER", DeliveryStatuses.DEAD_LETTER);
    }
}
