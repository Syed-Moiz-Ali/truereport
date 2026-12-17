package com.truereport.tenancy;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.storage.ObjectStorage;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.http.HttpStatus;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.net.URI;
import java.time.Duration;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M4-01: brand logo storage. Hermetic: repository is a mock, the storage is an
 * in-memory {@link ObjectStorage}, the organisation is a plain entity.
 */
class BrandAssetServiceTest {

    private static final UUID ORG_A = UUID.randomUUID();
    private static final UUID ORG_B = UUID.randomUUID();

    private MemoryStorage storage;
    private BrandAssetService service;
    private Organisation orgA;
    private Organisation orgB;

    @BeforeEach
    void setUp() {
        storage = new MemoryStorage();
        OrganisationRepository organisations = Mockito.mock(OrganisationRepository.class);
        orgA = new Organisation("Org A", "org-a");
        orgB = new Organisation("Org B", "org-b");
        Mockito.when(organisations.findById(ORG_A)).thenReturn(Optional.of(orgA));
        Mockito.when(organisations.findById(ORG_B)).thenReturn(Optional.of(orgB));
        Mockito.when(organisations.save(Mockito.any()))
                .thenAnswer(call -> call.getArgument(0));
        service = new BrandAssetService(storage, organisations);
    }

    private static byte[] image(String format, int width, int height) {
        try {
            BufferedImage image = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            assertTrue(ImageIO.write(image, format, out), "JDK writer for " + format);
            return out.toByteArray();
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    private ApiException rejected(Runnable call) {
        ApiException failure = assertThrows(ApiException.class, call::run);
        assertEquals(HttpStatus.UNPROCESSABLE_ENTITY, failure.status());
        assertEquals("LOGO_INVALID", failure.code());
        assertEquals("logo", failure.issues().getFirst().field());
        return failure;
    }

    // ------------------------------------------------------------ roundtrip

    @Test
    void saveReadDeleteRoundtrip() {
        byte[] png = image("png", 8, 8);
        String key = service.saveLogo(ORG_A, "image/png", png);

        assertEquals(BrandAssetService.logoKey(ORG_A, "png"), key);
        assertEquals(key, orgA.getLogoKey());
        assertTrue(key.startsWith("orgs/" + ORG_A + "/brand/"));
        assertEquals("image/png", storage.contentTypes.get(key));

        var logo = service.readLogo(ORG_A).orElseThrow();
        assertEquals("image/png", logo.contentType());
        assertArrayEquals(png, logo.content());

        service.deleteLogo(ORG_A);
        assertNull(orgA.getLogoKey());
        assertTrue(service.readLogo(ORG_A).isEmpty());
        assertFalse(storage.objects.containsKey(key));
    }

    @Test
    void jpegStoresJpgKeyAndContentType() {
        String key = service.saveLogo(ORG_A, "IMAGE/JPEG", image("jpg", 8, 8));
        assertEquals(BrandAssetService.logoKey(ORG_A, "jpg"), key);
        assertEquals("image/jpeg", service.readLogo(ORG_A).orElseThrow().contentType());
    }

    @Test
    void noLogoReadsEmptyAndDeleteIsNoOp() {
        assertTrue(service.readLogo(ORG_A).isEmpty());
        service.deleteLogo(ORG_A);
        assertTrue(storage.objects.isEmpty());
    }

    @Test
    void replaceWritesNewKeyAndDeletesPrevious() {
        String pngKey = service.saveLogo(ORG_A, "image/png", image("png", 8, 8));
        String jpgKey = service.saveLogo(ORG_A, "image/jpeg", image("jpg", 8, 8));

        assertNotEquals(pngKey, jpgKey);
        assertEquals(jpgKey, orgA.getLogoKey());
        assertFalse(storage.objects.containsKey(pngKey), "old logo deleted after the write");
        assertEquals("image/jpeg", service.readLogo(ORG_A).orElseThrow().contentType());
    }

    @Test
    void replaceWithSameExtensionOverwritesInPlace() {
        String first = service.saveLogo(ORG_A, "image/png", image("png", 8, 8));
        String second = service.saveLogo(ORG_A, "image/png", image("png", 16, 16));
        assertEquals(first, second);
        assertTrue(storage.objects.containsKey(second));
    }

    // ----------------------------------------------------------- validation

    @Test
    void rejectsUnsupportedContentTypes() {
        rejected(() -> service.saveLogo(ORG_A, "image/svg+xml", image("png", 8, 8)));
        rejected(() -> service.saveLogo(ORG_A, "image/webp", image("png", 8, 8)));
        rejected(() -> service.saveLogo(ORG_A, "text/html", "<html></html>".getBytes()));
        rejected(() -> service.saveLogo(ORG_A, null, image("png", 8, 8)));
        assertTrue(storage.objects.isEmpty());
    }

    @Test
    void rejectsEmptyAndOversizedContent() {
        rejected(() -> service.saveLogo(ORG_A, "image/png", new byte[0]));
        rejected(() -> service.saveLogo(ORG_A, "image/png",
                new byte[(int) BrandAssetService.MAX_BYTES + 1]));
        assertTrue(storage.objects.isEmpty());
    }

    @Test
    void rejectsContentThatDoesNotMatchTheDeclaredType() {
        rejected(() -> service.saveLogo(ORG_A, "image/png", image("jpg", 8, 8)));
        rejected(() -> service.saveLogo(ORG_A, "image/jpeg", image("png", 8, 8)));
        assertTrue(storage.objects.isEmpty());
    }

    @Test
    void rejectsDimensionsAbove1024() {
        rejected(() -> service.saveLogo(ORG_A, "image/png", image("png", 1025, 1)));
        rejected(() -> service.saveLogo(ORG_A, "image/jpeg", image("jpg", 1, 1025)));
        assertTrue(storage.objects.isEmpty());
    }

    @Test
    void acceptsThe1024Boundary() {
        service.saveLogo(ORG_A, "image/png", image("png", 1024, 1024));
        assertTrue(service.readLogo(ORG_A).isPresent());
    }

    // ------------------------------------------------------------ tenancy

    @Test
    void assetsAreOrgScopedAndNeverCrossRead() {
        byte[] bytesA = image("png", 8, 8);
        byte[] bytesB = image("png", 4, 4);
        String keyA = service.saveLogo(ORG_A, "image/png", bytesA);
        String keyB = service.saveLogo(ORG_B, "image/png", bytesB);

        assertTrue(keyA.startsWith("orgs/" + ORG_A + "/"));
        assertTrue(keyB.startsWith("orgs/" + ORG_B + "/"));
        assertArrayEquals(bytesA, service.readLogo(ORG_A).orElseThrow().content());
        assertArrayEquals(bytesB, service.readLogo(ORG_B).orElseThrow().content());

        // A corrupted/foreign key is refused instead of serving another tenant's asset.
        orgA.setLogoKey(keyB);
        assertThrows(IllegalStateException.class, () -> service.readLogo(ORG_A));

        orgA.setLogoKey(BrandAssetService.orgPrefix(ORG_A) + "logo.gif");
        assertThrows(IllegalStateException.class, () -> service.readLogo(ORG_A));
    }

    @Test
    void unknownOrganisationIsNeutralNotFound() {
        UUID missing = UUID.randomUUID();
        ApiException save = assertThrows(ApiException.class,
                () -> service.saveLogo(missing, "image/png", image("png", 8, 8)));
        assertEquals(HttpStatus.NOT_FOUND, save.status());
        ApiException read = assertThrows(ApiException.class, () -> service.readLogo(missing));
        assertEquals(HttpStatus.NOT_FOUND, read.status());
        ApiException delete = assertThrows(ApiException.class, () -> service.deleteLogo(missing));
        assertEquals(HttpStatus.NOT_FOUND, delete.status());
    }

    // ------------------------------------------------------------ helpers

    /** Minimal in-memory ObjectStorage; presigned URLs are never used here. */
    private static final class MemoryStorage implements ObjectStorage {
        private final Map<String, byte[]> objects = new HashMap<>();
        private final Map<String, String> contentTypes = new HashMap<>();

        @Override
        public void put(String key, byte[] content, String contentType) {
            objects.put(key, content.clone());
            contentTypes.put(key, contentType);
        }

        @Override
        public byte[] get(String key) {
            byte[] content = objects.get(key);
            if (content == null) {
                throw new IllegalStateException("Object is missing");
            }
            return content.clone();
        }

        @Override
        public URI presignedGet(String key, Duration ttl) {
            throw new UnsupportedOperationException();
        }

        @Override
        public URI presignedPut(String key, Duration ttl, String contentType) {
            throw new UnsupportedOperationException();
        }

        @Override
        public void delete(String key) {
            objects.remove(key);
            contentTypes.remove(key);
        }
    }
}
