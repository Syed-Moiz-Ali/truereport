package com.truereport.masterdata;

import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * FULLTEST F2 (masterdata entities): MasterItemVersion defaults, JSON
 * payload setters and publish transition; GuideImage accessors and retire.
 */
class MasterEntitiesLifecycleTest {

    @Test
    void masterItemVersionDefaults() {
        UUID itemId = UUID.randomUUID();
        MasterItemVersion version = new MasterItemVersion(itemId, 3);
        assertEquals(itemId, version.getItemId());
        assertEquals(3, version.getVersionNo());
        assertEquals("DRAFT", version.getStatus());
        assertEquals("OPTIONAL", version.getNoteRequirement());
        assertEquals("NONE", version.getEvidenceRequirement());
        assertEquals(0, version.getMinPhotos());
        assertNull(version.getResultOptionsJson());
        assertNull(version.getSeverityPolicyJson());
        assertNull(version.getApplicabilityJson());
        assertNull(version.getReasonCodesJson());
        assertNull(version.getEquipmentIdsJson());
        assertNull(version.getGuideImageId());
        assertNull(version.getPublishedAt());
        assertNull(version.getPublishedBy());
        assertNull(version.getId());
    }

    @Test
    void masterItemVersionSettersAndPublish() {
        MasterItemVersion version = new MasterItemVersion(UUID.randomUUID(), 1);
        version.setResultOptionsJson("[\"PASS\"]");
        version.setSeverityPolicyJson("{\"cap\":40}");
        version.setApplicabilityJson("{\"vehicles\":[]}");
        version.setReasonCodesJson("[\"WORN\"]");
        version.setNoteRequirement("REQUIRED");
        version.setEvidenceRequirement("PHOTO");
        version.setMinPhotos(2);
        version.setEquipmentIdsJson("[\"lift\"]");
        UUID guideImageId = UUID.randomUUID();
        version.setGuideImageId(guideImageId);

        assertEquals("[\"PASS\"]", version.getResultOptionsJson());
        assertEquals("{\"cap\":40}", version.getSeverityPolicyJson());
        assertEquals("{\"vehicles\":[]}", version.getApplicabilityJson());
        assertEquals("[\"WORN\"]", version.getReasonCodesJson());
        assertEquals("REQUIRED", version.getNoteRequirement());
        assertEquals("PHOTO", version.getEvidenceRequirement());
        assertEquals(2, version.getMinPhotos());
        assertEquals("[\"lift\"]", version.getEquipmentIdsJson());
        assertEquals(guideImageId, version.getGuideImageId());

        UUID actor = UUID.randomUUID();
        LocalDateTime at = LocalDateTime.of(2026, 1, 2, 9, 30);
        version.publish(actor, at);
        assertEquals("PUBLISHED", version.getStatus());
        assertEquals(actor, version.getPublishedBy());
        assertEquals(at, version.getPublishedAt());
    }

    @Test
    void masterItemVersionEnsureIdIsIdempotent() {
        MasterItemVersion version = new MasterItemVersion(UUID.randomUUID(), 1);
        version.ensureId();
        assertNotNull(version.getId());
        UUID id = version.getId();
        version.ensureId();
        assertEquals(id, version.getId());
    }

    @Test
    void guideImageAccessorsAndRetire() {
        UUID uploadedBy = UUID.randomUUID();
        byte[] hash = new byte[]{4, 5, 6};
        GuideImage image = new GuideImage(
                "guide/images/brake.png", hash, "image/png", 2048L, 800, 600,
                "internal", uploadedBy);
        assertEquals("guide/images/brake.png", image.getStorageKey());
        assertArrayEquals(hash, image.getContentHash());
        assertEquals("image/png", image.getMime());
        assertEquals(2048L, image.getBytes());
        assertEquals(800, image.getWidth());
        assertEquals(600, image.getHeight());
        assertEquals("ACTIVE", image.getStatus());
        assertEquals("internal", image.getLicenceNote());
        assertEquals(uploadedBy, image.getUploadedBy());
        assertNull(image.getId());

        image.retire();
        assertEquals("RETIRED", image.getStatus());

        image.ensureId();
        assertNotNull(image.getId());
        UUID id = image.getId();
        image.ensureId();
        assertEquals(id, image.getId());
    }

    @Test
    void guideImageNullableDimensions() {
        GuideImage image = new GuideImage(
                "k", new byte[]{1}, "image/webp", 10L, null, null, null, UUID.randomUUID());
        assertNull(image.getWidth());
        assertNull(image.getHeight());
        assertNull(image.getLicenceNote());
    }
}
