package com.truereport.inspections;

import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * FULLTEST F2 (legacy inspection entities): constructor state, Assessment
 * update revision semantics, EvidenceAsset upload lifecycle transitions
 * (token clearing + normalized derivatives), and snapshot/history
 * record immutability of identity.
 */
class InspectionsEntityTest {

    private final UUID workshopId = UUID.randomUUID();
    private final UUID jobId = UUID.randomUUID();
    private final UUID itemId = UUID.randomUUID();
    private final UUID techId = UUID.randomUUID();

    @Test
    void assessmentStartsAtServerRevisionOneAndUpdateBumpsIt() {
        Assessment a = new Assessment(workshopId, jobId, itemId, techId,
                "NO_ISSUE_OBSERVED", null, "ok", "en", null, null, 5L, 0);
        assertEquals(workshopId, a.getWorkshopId());
        assertEquals(jobId, a.getJobId());
        assertEquals(itemId, a.getInspectionItemId());
        assertEquals(techId, a.getTechnicianId());
        assertEquals("NO_ISSUE_OBSERVED", a.getResultCode());
        assertEquals(5L, a.getClientRevision());
        assertEquals(1L, a.getServerRevision());
        assertEquals(0, a.getBaseVersion());

        a.update("DEFECT_FOUND", "MAJOR", "worn", "en", "WEAR", "Replace", 6L, 1);
        assertEquals("DEFECT_FOUND", a.getResultCode());
        assertEquals("MAJOR", a.getSeverityCode());
        assertEquals("worn", a.getNoteText());
        assertEquals("en", a.getNoteLanguage());
        assertEquals("WEAR", a.getReasonCode());
        assertEquals("Replace", a.getReasonText());
        assertEquals(6L, a.getClientRevision());
        assertEquals(1, a.getBaseVersion());
        assertEquals(2L, a.getServerRevision(), "update bumps the server revision");

        a.ensureId();
        UUID id = a.getId();
        assertNotNull(id);
        a.ensureId();
        assertEquals(id, a.getId(), "ensureId is idempotent once assigned");
    }

    @Test
    void evidenceAssetLifecycleClearsUploadTokenAtEveryTerminalTransition() {
        byte[] hash = {1, 2, 3};
        EvidenceAsset asset = new EvidenceAsset(
                UUID.randomUUID(), workshopId, jobId, itemId, null,
                "jobs/x/photo.jpg", hash, "image/jpeg", 42L,
                LocalDateTime.now(), techId);
        assertEquals("jobs/x/photo.jpg", asset.getStorageKey());
        assertArrayEquals(hash, asset.getContentHash());
        assertEquals("image/jpeg", asset.getMime());
        assertEquals(42L, asset.getBytes());
        assertEquals(techId, asset.getUploadedBy());
        assertEquals("PENDING", asset.getUploadStatus());

        UUID assessmentId = UUID.randomUUID();
        asset.setAssessmentId(assessmentId);
        assertEquals(assessmentId, asset.getAssessmentId());

        asset.setUploadToken(new byte[]{9}, LocalDateTime.now().plusMinutes(5));
        assertNotNull(asset.getUploadTokenHash());
        asset.markReceived();
        assertEquals("RECEIVED", asset.getUploadStatus());
        assertNull(asset.getUploadTokenHash(), "received clears the upload token");
        assertNull(asset.getUploadTokenExpiresAt());

        asset.setUploadToken(new byte[]{8}, LocalDateTime.now().plusMinutes(5));
        asset.markVerified("jobs/x/photo.public.jpg", new byte[]{7}, 40L, "image/jpeg", 1600, 1200);
        assertEquals("VERIFIED", asset.getUploadStatus());
        assertEquals("jobs/x/photo.public.jpg", asset.getNormalizedStorageKey());
        assertArrayEquals(new byte[]{7}, asset.getNormalizedHash());
        assertEquals(40L, asset.getNormalizedBytes());
        assertEquals("image/jpeg", asset.getNormalizedMime());
        assertEquals(1600, asset.getWidth());
        assertEquals(1200, asset.getHeight());
        assertNull(asset.getUploadTokenHash(), "verified clears the upload token");

        asset.setUploadToken(new byte[]{6}, LocalDateTime.now().plusMinutes(5));
        asset.markRejected();
        assertEquals("REJECTED", asset.getUploadStatus());
        assertNull(asset.getUploadTokenHash(), "rejected clears the upload token");

        LocalDateTime deletedAt = LocalDateTime.now();
        asset.delete(techId, deletedAt);
        assertEquals(deletedAt, asset.getDeletedAt());
        assertEquals(techId, asset.getDeletedBy());
    }

    @Test
    void consentFindingAndSnapshotsCarryTheirConstructorState() {
        byte[] wordingHash = {4, 5};
        ConsentRecord consent = new ConsentRecord(workshopId, jobId, "PUBLIC_LINK",
                "GRANTED", "v3", wordingHash, techId, "IN_PERSON", "form-7");
        assertEquals(workshopId, consent.getWorkshopId());
        assertEquals(jobId, consent.getJobId());
        assertEquals("PUBLIC_LINK", consent.getConsentType());
        assertEquals("GRANTED", consent.getStatus());
        assertEquals("v3", consent.getWordingVersion());
        assertArrayEquals(wordingHash, consent.getWordingHash());
        assertEquals(techId, consent.getCapturedBy());
        assertNotNull(consent.getCapturedAt());
        assertEquals("IN_PERSON", consent.getChannel());
        assertEquals("form-7", consent.getEvidenceRef());
        consent.ensureId();
        assertNotNull(consent.getId());

        Finding finding = new Finding(workshopId, jobId, UUID.randomUUID(),
                "MAJOR", "Pads worn", "Replace pads");
        assertEquals("MAJOR", finding.getSeverityCode());
        assertEquals("Pads worn", finding.getDescription());
        assertEquals("Replace pads", finding.getRecommendation());
        assertNotNull(finding.getCreatedAt());
        finding.ensureId();
        assertNotNull(finding.getId());

        byte[] snapHash = {1};
        InspectionItemSnapshot itemSnap = new InspectionItemSnapshot(
                workshopId, jobId, itemId, 3, "{\"label\":\"Pads\"}", snapHash);
        assertEquals(itemId, itemSnap.getMasterItemVersionId());
        assertEquals(3, itemSnap.getSortOrder());
        assertEquals("{\"label\":\"Pads\"}", itemSnap.getItemJson());
        assertArrayEquals(snapHash, itemSnap.getSnapshotHash());
        itemSnap.ensureId();
        assertNotNull(itemSnap.getId());

        InspectionFinalSnapshot finalSnap = new InspectionFinalSnapshot(
                workshopId, jobId, "{\"reportNumber\":\"R1\"}", snapHash);
        assertEquals("{\"reportNumber\":\"R1\"}", finalSnap.getSnapshotJson());
        assertArrayEquals(snapHash, finalSnap.getSnapshotHash());
        assertNotNull(finalSnap.getCreatedAt());
        finalSnap.ensureId();
        assertNotNull(finalSnap.getId());

        InspectionStatusHistory history = new InspectionStatusHistory(
                workshopId, jobId, "DRAFT", "ASSIGNED", techId, "fulltest");
        assertEquals("DRAFT", history.getFromStatus());
        assertEquals("ASSIGNED", history.getToStatus());
        assertEquals(techId, history.getActorId());
        assertNotNull(history.getOccurredAt());
        assertEquals("fulltest", history.getReason());
        history.ensureId();
        assertNotNull(history.getId());
    }
}
