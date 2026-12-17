package com.truereport.tenancy;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M4-05: organisation resolution for public artefacts. Every unknown or
 * broken input must degrade to the platform defaults - a public report can
 * never fail because of branding.
 */
class BrandResolverTest {

    private OrganisationRepository organisations;
    private WorkshopRepository workshops;
    private BrandAssetService logos;
    private BrandResolver resolver;

    @BeforeEach
    void setUp() {
        organisations = Mockito.mock(OrganisationRepository.class);
        workshops = Mockito.mock(WorkshopRepository.class);
        logos = Mockito.mock(BrandAssetService.class);
        resolver = new BrandResolver(organisations, workshops, logos);
    }

    @Test
    void missingOrganisationResolvesToPlatformDefaults() {
        assertEquals("TrueReport", resolver.forOrganisation(null).name());
        assertEquals("TrueReport", resolver.forOrganisation(UUID.randomUUID()).name());
        assertEquals("#006C49", resolver.forOrganisation(UUID.randomUUID()).primaryColor());
    }

    @Test
    void workshopResolvesThroughItsOrganisation() {
        UUID orgId = UUID.randomUUID();
        UUID workshopId = UUID.randomUUID();
        Organisation organisation = new Organisation("Acme Holdings", "acme");
        organisation.setBrandName("Acme Inspections");
        organisation.setPrimaryColor("#123456");
        organisation.setAccentColor("#654321");
        Workshop workshop = new Workshop("Acme Branch");
        workshop.setOrganisationId(orgId);
        Mockito.when(workshops.findById(workshopId)).thenReturn(Optional.of(workshop));
        Mockito.when(organisations.findById(orgId)).thenReturn(Optional.of(organisation));

        BrandProfile brand = resolver.forWorkshop(workshopId);
        assertEquals("Acme Inspections", brand.name());
        assertEquals("#123456", brand.primaryColor());
        assertEquals("#654321", brand.accentColor());
        assertTrue(brand.branded());
    }

    @Test
    void unknownWorkshopOrBranchWithoutOrganisationResolvesToDefaults() {
        assertEquals("TrueReport", resolver.forWorkshop(UUID.randomUUID()).name());

        UUID workshopId = UUID.randomUUID();
        Mockito.when(workshops.findById(workshopId))
                .thenReturn(Optional.of(new Workshop("Orphan Branch")));
        assertEquals("TrueReport", resolver.forWorkshop(workshopId).name());
    }

    @Test
    void stringWorkshopIdsTolerateMalformedValues() {
        assertEquals("TrueReport", resolver.forWorkshop((String) null).name());
        assertEquals("TrueReport", resolver.forWorkshop(" ").name());
        assertEquals("TrueReport", resolver.forWorkshop("not-a-uuid").name());
    }

    @Test
    void invalidStoredColoursFallBackPerField() {
        UUID orgId = UUID.randomUUID();
        Organisation organisation = new Organisation("Acme", "acme");
        organisation.setBrandName("  Acme  ");
        organisation.setPrimaryColor("red");
        organisation.setAccentColor("#0a0a0a");
        Mockito.when(organisations.findById(orgId)).thenReturn(Optional.of(organisation));

        BrandProfile brand = resolver.forOrganisation(orgId);
        assertEquals("Acme", brand.name());
        assertEquals("#006C49", brand.primaryColor(), "invalid primary inherits");
        assertEquals("#0A0A0A", brand.accentColor(), "valid accent normalises to upper case");
    }

    @Test
    void unreadableLogoDegradesToNoLogo() {
        UUID orgId = UUID.randomUUID();
        Organisation organisation = new Organisation("Acme", "acme");
        organisation.setLogoKey("orgs/" + orgId + "/brand/logo.png");
        Mockito.when(organisations.findById(orgId)).thenReturn(Optional.of(organisation));
        Mockito.when(logos.readLogo(Mockito.any()))
                .thenThrow(new IllegalStateException("object missing"));

        BrandProfile brand = resolver.forOrganisation(orgId);
        assertFalse(brand.hasLogo());
    }

    @Test
    void storedLogoIsCarriedIntoTheProfile() {
        UUID orgId = UUID.randomUUID();
        Organisation organisation = new Organisation("Acme", "acme");
        organisation.setLogoKey("orgs/" + orgId + "/brand/logo.png");
        Mockito.when(organisations.findById(orgId)).thenReturn(Optional.of(organisation));
        Mockito.when(logos.readLogo(Mockito.any()))
                .thenReturn(Optional.of(new BrandAssetService.BrandLogo(
                        new byte[]{1, 2, 3}, "image/png")));

        BrandProfile brand = resolver.forOrganisation(orgId);
        assertTrue(brand.hasLogo());
        assertEquals("image/png", brand.logoMime());
        assertTrue(brand.logoUrl().endsWith("?slug=acme"));
    }

    @Test
    void slugResolutionNeverFailsForUnknownOrBlankSlugs() {
        assertEquals("TrueReport", resolver.forSlug(null).name());
        assertEquals("TrueReport", resolver.forSlug("  ").name());
        assertEquals("TrueReport", resolver.forSlug("nobody").name());

        Organisation organisation = new Organisation("Acme", "acme");
        organisation.setBrandName("Acme Inspections");
        Mockito.when(organisations.findBySlug("acme")).thenReturn(Optional.of(organisation));
        assertEquals("Acme Inspections", resolver.forSlug(" acme ").name());
    }
}
