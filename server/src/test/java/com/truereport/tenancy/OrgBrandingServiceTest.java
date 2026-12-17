package com.truereport.tenancy;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.tenancy.api.OrgBrandingDtos.OrgBrandingDto;
import com.truereport.tenancy.api.OrgBrandingDtos.UpdateBrandingRequest;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.http.HttpStatus;
import org.springframework.test.util.ReflectionTestUtils;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.net.URI;
import java.time.Duration;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

/**
 * M4-02: organisation brand profile validation and permission gates
 * (M4-white-label §E/§F/§G/§L). Hermetic: repository and audit are mocks, the
 * logo storage is in-memory, permissions use the real M2-02 catalogue.
 */
class OrgBrandingServiceTest {

    private static final UUID ORG_A = UUID.randomUUID();

    private OrganisationRepository organisations;
    private MemoryStorage storage;
    private FieldAuditService audit;
    private SimpleMeterRegistry meters;
    private OrgBrandingService service;
    private Organisation org;

    @BeforeEach
    void setUp() {
        organisations = Mockito.mock(OrganisationRepository.class);
        storage = new MemoryStorage();
        audit = Mockito.mock(FieldAuditService.class);
        meters = new SimpleMeterRegistry();
        org = new Organisation("Org A", "org-a");
        ReflectionTestUtils.setField(org, "id", ORG_A);
        Mockito.when(organisations.findById(ORG_A)).thenReturn(Optional.of(org));
        Mockito.when(organisations.save(Mockito.any())).thenAnswer(call -> call.getArgument(0));
        service = new OrgBrandingService(organisations, new BrandAssetService(storage, organisations),
                audit, meters);
    }

    private static CurrentUser orgUser(String orgRole) {
        return new CurrentUser(UUID.randomUUID(), "user@test", orgRole, null, null,
                ORG_A, "ORG", orgRole, Set.of());
    }

    private static CurrentUser owner() {
        return orgUser("ORG_OWNER");
    }

    private static CurrentUser areaManager() {
        return orgUser("AREA_MANAGER");
    }

    private static CurrentUser technician() {
        return new CurrentUser(UUID.randomUUID(), "tech@test", "TECHNICIAN",
                UUID.randomUUID(), null, ORG_A, "WORKSHOP", null, Set.of());
    }

    private static CurrentUser platformOwner() {
        return new CurrentUser(UUID.randomUUID(), "platform@test", "PLATFORM_OWNER", null, null);
    }

    private static UpdateBrandingRequest request(String brandName, String primary,
                                                 String accent, String email) {
        return new UpdateBrandingRequest(brandName, primary, accent, email);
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
        assertEquals("BRAND_INVALID", failure.code());
        return failure;
    }

    // --------------------------------------------------------------- reads

    @Test
    void unbrandedOrganisationResolvesPlatformDefaults() {
        OrgBrandingDto dto = service.branding(owner());
        assertEquals(ORG_A, dto.organisationId());
        assertNull(dto.brandName());
        assertNull(dto.primaryColor());
        assertNull(dto.accentColor());
        assertFalse(dto.hasLogo());
        assertNull(dto.logoUrl());
        assertEquals("TrueReport", dto.effective().brandName());
        assertEquals("#006C49", dto.effective().primaryColor());
        assertEquals("#006C49", dto.effective().accentColor());
        assertNull(dto.effective().supportEmail());
    }

    @Test
    void areaManagerReadsInheritedValuesButPlatformAndBranchRolesCannot() {
        assertEquals("TrueReport", service.branding(areaManager()).effective().brandName());
        for (CurrentUser denied : new CurrentUser[]{technician(), platformOwner()}) {
            ApiException failure = assertThrows(ApiException.class,
                    () -> service.branding(denied));
            assertEquals(HttpStatus.FORBIDDEN, failure.status());
        }
    }

    // -------------------------------------------------------------- writes

    @Test
    void updatePersistsNormalisedProfileAndEffectiveValues() {
        CurrentUser actor = owner();
        OrgBrandingDto dto = service.update(actor,
                request("  Acme Inspections ", "#006c49", null, " support@acme.test "), null);

        assertEquals("Acme Inspections", dto.brandName());
        assertEquals("#006C49", dto.primaryColor());
        assertEquals("#006C49", dto.effective().primaryColor());
        assertEquals("support@acme.test", dto.supportEmail());
        assertEquals("Acme Inspections", org.getBrandName());
        assertEquals("#006C49", org.getPrimaryColor());
        verify(organisations).save(org);
        verify(audit).record(eq(actor), eq("BRAND_UPDATED"), eq("ORGANISATION"),
                eq(ORG_A.toString()), any(), any(), isNull(), isNull());
        // Three changed fields (name, primary, email) - accent untouched.
        assertEquals(1.0, meters.get("truereport.branding.updated").tag("field", "brandName")
                .counter().count());
        assertEquals(1.0, meters.get("truereport.branding.updated").tag("field", "primaryColor")
                .counter().count());
        assertNull(meters.find("truereport.branding.updated").tag("field", "accentColor")
                .counter());
    }

    @Test
    void blankFieldsClearBackToInherit() {
        service.update(owner(), request("Acme", "#006C49", "#006C49", "s@acme.test"), null);
        OrgBrandingDto cleared = service.update(owner(), request("", "", "", ""), null);

        assertNull(cleared.brandName());
        assertNull(cleared.primaryColor());
        assertNull(cleared.accentColor());
        assertNull(cleared.supportEmail());
        assertEquals("TrueReport", cleared.effective().brandName());
        assertEquals("#006C49", cleared.effective().primaryColor());
    }

    @Test
    void nullFieldsAreUnchanged() {
        service.update(owner(), request("Acme", "#006C49", null, null), null);
        OrgBrandingDto dto = service.update(owner(), request(null, null, null, null), null);
        assertEquals("Acme", dto.brandName());
        assertEquals("#006C49", dto.primaryColor());
    }

    @Test
    void areaManagerCannotWriteAndNothingIsSaved() {
        for (Runnable write : new Runnable[]{
                () -> service.update(areaManager(), request("Acme", null, null, null), null),
                () -> service.uploadLogo(areaManager(), "image/png", image("png", 8, 8), null),
                () -> service.deleteLogo(areaManager(), null)}) {
            ApiException failure = assertThrows(ApiException.class, write::run);
            assertEquals(HttpStatus.FORBIDDEN, failure.status());
        }
        verify(organisations, never()).save(any());
        assertTrue(storage.objects.isEmpty());
    }

    @Test
    void invalidHexEmailAndNameAreOneRejection() {
        ApiException failure = rejected(() -> service.update(owner(),
                request("x".repeat(121), "#12345", "red", "not-an-email"), null));

        assertEquals(4, failure.issues().size());
        assertEquals(Set.of("brandName", "primaryColor", "accentColor", "supportEmail"),
                failure.issues().stream().map(issue -> issue.field())
                        .collect(java.util.stream.Collectors.toSet()));
        assertTrue(failure.properties().isEmpty(), "no ratios for unparsable colours");
        verify(organisations, never()).save(any());
        verify(audit, never()).record(any(), any(), any(), any(), any(), any(), any(), any());
    }

    @Test
    void lowContrastPrimaryIsRejectedWithRatios() {
        ApiException failure = rejected(() -> service.update(owner(),
                request(null, "#10B981", null, null), null));

        assertEquals("primaryColor", failure.issues().getFirst().field());
        assertEquals("BRAND_CONTRAST_INSUFFICIENT", failure.issues().getFirst().code());
        @SuppressWarnings("unchecked")
        Map<String, Map<String, Double>> ratios =
                (Map<String, Map<String, Double>>) failure.properties().get("contrastRatios");
        assertEquals(2.54, ratios.get("primaryColor").get("#FFFFFF"), 0.01);
        verify(organisations, never()).save(any());
    }

    @Test
    void lowContrastAccentIsRejectedOnEitherSurface() {
        // Too light for a white surface...
        rejected(() -> service.update(owner(), request(null, null, "#FFD700", null), null));
        // ...and too dark for a dark one.
        rejected(() -> service.update(owner(), request(null, null, "#0A0A0A", null), null));
    }

    @Test
    void currentBrandColorIsAccepted() {
        OrgBrandingDto dto = service.update(owner(),
                request(null, "#006C49", "#006C49", null), null);
        assertEquals("#006C49", dto.effective().primaryColor());
        assertEquals("#006C49", dto.effective().accentColor());
    }

    // ---------------------------------------------------------------- logo

    @Test
    void logoUploadReadDeleteRoundtripIsAudited() {
        CurrentUser actor = owner();
        byte[] png = image("png", 8, 8);
        OrgBrandingDto dto = service.uploadLogo(actor, "image/png; charset=binary", png, null);
        assertTrue(dto.hasLogo());
        assertEquals(OrgBrandingService.LOGO_URL, dto.logoUrl());

        BrandAssetService.BrandLogo logo = service.logo(areaManager());
        assertEquals("image/png", logo.contentType());
        assertArrayEquals(png, logo.content());

        service.deleteLogo(actor, null);
        ApiException missing = assertThrows(ApiException.class, () -> service.logo(owner()));
        assertEquals(HttpStatus.NOT_FOUND, missing.status());
        verify(audit, Mockito.times(2)).record(eq(actor), eq("BRAND_LOGO_CHANGED"),
                eq("ORGANISATION"), eq(ORG_A.toString()), any(), any(), isNull(), isNull());
    }

    @Test
    void deleteWithoutLogoIsNeutralNotFound() {
        ApiException failure = assertThrows(ApiException.class,
                () -> service.deleteLogo(owner(), null));
        assertEquals(HttpStatus.NOT_FOUND, failure.status());
    }

    @Test
    void rejectedLogoCountsAndStoresNothing() {
        ApiException failure = assertThrows(ApiException.class,
                () -> service.uploadLogo(owner(), "text/html", "<html></html>".getBytes(), null));
        assertEquals("LOGO_INVALID", failure.code());
        assertEquals(HttpStatus.UNPROCESSABLE_ENTITY, failure.status());
        assertEquals(1.0, meters.get("truereport.branding.logo_rejected")
                .tag("reason", "LOGO_INVALID").counter().count());
        assertTrue(storage.objects.isEmpty());
        verify(audit, never()).record(any(), any(), any(), any(), any(), any(), any(), any());
    }

    // -------------------------------------------------------------- helpers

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
