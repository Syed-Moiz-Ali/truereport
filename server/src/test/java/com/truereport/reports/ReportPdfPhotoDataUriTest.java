package com.truereport.reports;

import com.truereport.shared.storage.ObjectStorage;
import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QA-E2: every photo rendered by the print template must carry an embedded
 * data URI. Item photos use the derivative UUID as id; the gallery showcase
 * uses {@code "photo-<uuid>"} ids with a null imageUrl on the print path.
 */
class ReportPdfPhotoDataUriTest {

    private static final ObjectStorage STORAGE = new ObjectStorage() {
        @Override
        public void put(String key, byte[] content, String contentType) {
            throw new UnsupportedOperationException();
        }

        @Override
        public byte[] get(String key) {
            return ("bytes-for:" + key).getBytes(StandardCharsets.UTF_8);
        }

        @Override
        public java.net.URI presignedGet(String key, java.time.Duration ttl) {
            throw new UnsupportedOperationException();
        }

        @Override
        public java.net.URI presignedPut(String key, java.time.Duration ttl, String contentType) {
            throw new UnsupportedOperationException();
        }

        @Override
        public void delete(String key) {
            throw new UnsupportedOperationException();
        }
    };

    private static EvidenceDerivative derivative(UUID id) {
        return new EvidenceDerivative(id, UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(),
                "PUBLIC_FULL", "reports/key-" + id, new byte[]{1, 2, 3},
                "image/jpeg", 9L, 10, 10);
    }

    private static Map<String, Object> photo(Object id) {
        Map<String, Object> photo = new LinkedHashMap<>();
        photo.put("id", id);
        photo.put("title", "Engine Oil");
        photo.put("imageUrl", null);
        return photo;
    }

    @Test
    void uuidAndPrefixedIdsBothResolve() {
        UUID itemId = UUID.randomUUID();
        UUID galleryId = UUID.randomUUID();
        Map<UUID, EvidenceDerivative> byId = Map.of(
                itemId, derivative(itemId),
                galleryId, derivative(galleryId));

        List<Map<String, Object>> showcase = new ArrayList<>();
        showcase.add(photo("photo-" + galleryId));
        showcase.add(photo(UUID.randomUUID()));

        ReportPdfService.addDataUrisToPhotos(showcase, byId, STORAGE);

        String dataUri = (String) showcase.get(0).get("dataUri");
        assertNotNull(dataUri, "gallery photo must get a data URI");
        assertTrue(dataUri.startsWith("data:image/jpeg;base64,"));
        assertNull(showcase.get(1).get("dataUri"), "unknown derivative keeps imageUrl fallback");
    }

    @Test
    void itemListsGetDataUris() {
        UUID itemId = UUID.randomUUID();
        Map<UUID, EvidenceDerivative> byId = Map.of(itemId, derivative(itemId));
        Map<String, Object> item = new LinkedHashMap<>();
        List<Map<String, Object>> photos = new ArrayList<>();
        photos.add(photo(itemId));
        item.put("photos", photos);

        ReportPdfService.addDataUris(List.of(item), byId, STORAGE);

        assertNotNull(photos.get(0).get("dataUri"));
    }

    @Test
    void nullAndEmptyInputsAreSafe() {
        assertDoesNotThrow(() -> ReportPdfService.addDataUris(null, Map.of(), STORAGE));
        assertDoesNotThrow(() -> ReportPdfService.addDataUrisToPhotos(null, Map.of(), STORAGE));
    }
}
