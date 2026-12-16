package com.truereport.tenancy;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.LanguageCatalog;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * L4-01: organisation language subset/default resolution. Hermetic: repository
 * and catalog are mocks, the organisation is a plain entity.
 */
class OrganisationLanguageServiceTest {

    private static final UUID ORG_ID = UUID.randomUUID();

    private OrganisationRepository organisations;
    private LanguageCatalog catalog;
    private OrganisationLanguageService service;

    @BeforeEach
    void setUp() {
        organisations = Mockito.mock(OrganisationRepository.class);
        catalog = Mockito.mock(LanguageCatalog.class);
        // Manifest order is deliberately not "English first": the service must
        // normalize to en first and keep the platform order otherwise.
        Mockito.when(catalog.languages()).thenReturn(List.of("en", "es", "fr", "ar"));
        service = new OrganisationLanguageService(organisations, catalog);
    }

    private Organisation org(String enabledCsv, String defaultLanguage) {
        Organisation organisation = new Organisation("Org", "org-" + ORG_ID);
        organisation.setEnabledLanguages(enabledCsv);
        organisation.setDefaultLanguage(defaultLanguage);
        Mockito.when(organisations.findById(ORG_ID)).thenReturn(Optional.of(organisation));
        return organisation;
    }

    // ------------------------------------------------------------ effective

    @Test
    void subsetIntersectsWithPlatformPreservingEnglishFirstOrder() {
        org("en,ar", null);
        assertEquals(List.of("en", "ar"), service.allowedLanguages(ORG_ID));

        org("ar", null);
        assertEquals(List.of("ar"), service.allowedLanguages(ORG_ID));

        // English first, then the platform order (en, es, fr, ar).
        org("AR , es", null);
        assertEquals(List.of("es", "ar"), service.allowedLanguages(ORG_ID));
    }

    @Test
    void emptyOrInvalidConfigMeansEveryPlatformLanguage() {
        org(null, null);
        assertEquals(List.of("en", "es", "fr", "ar"), service.allowedLanguages(ORG_ID));

        org("   ", null);
        assertEquals(List.of("en", "es", "fr", "ar"), service.allowedLanguages(ORG_ID));

        org("de,qq", null);
        assertEquals(List.of("en", "es", "fr", "ar"), service.allowedLanguages(ORG_ID));
    }

    @Test
    void platformAdminWithoutOrganisationGetsThePlatformList() {
        var config = service.config(null);
        assertEquals(List.of("en", "es", "fr", "ar"), config.allowedLanguages());
        assertEquals("en", config.defaultLanguage());
        Mockito.verifyNoInteractions(organisations);
    }

    @Test
    void unknownOrganisationFallsBackToPlatformList() {
        Mockito.when(organisations.findById(ORG_ID)).thenReturn(Optional.empty());
        assertEquals(List.of("en", "es", "fr", "ar"), service.allowedLanguages(ORG_ID));
    }

    // -------------------------------------------------------------- default

    @Test
    void defaultIsHonoredOnlyInsideTheSubset() {
        org("en,ar", "ar");
        assertEquals("ar", service.defaultLanguage(ORG_ID));

        // Default outside the enabled subset is ignored (never lock out).
        org("ar", "fr");
        assertEquals("ar", service.defaultLanguage(ORG_ID));

        // No default: English when enabled, else the first allowed code in
        // platform order.
        org("ar,es", null);
        assertEquals("es", service.defaultLanguage(ORG_ID));
        org("en,ar", null);
        assertEquals("en", service.defaultLanguage(ORG_ID));
    }

    @Test
    void userPreferenceOutsideSubsetResolvesToDefault() {
        org("en,ar", "ar");
        assertEquals("ar", service.resolveForUser("es", ORG_ID));
        assertEquals("en", service.resolveForUser("en", ORG_ID));
        assertEquals("ar", service.resolveForUser(null, ORG_ID));
    }

    // -------------------------------------------------------------- update

    @Test
    void updateValidatesAgainstPlatformAndStoresCsv() {
        Organisation organisation = org(null, null);
        var validated = service.validateForUpdate(organisation,
                List.of("ar", "en", "ar"), "ar");
        assertEquals(List.of("en", "ar"), validated.allowedLanguages());
        assertEquals("ar", validated.defaultLanguage());
        assertEquals("en,ar", service.toStoredCsv(validated.allowedLanguages(),
                service.platformLanguages()));
        // All languages enabled stores NULL (rollback shape).
        assertNull(service.toStoredCsv(service.platformLanguages(), service.platformLanguages()));
    }

    @Test
    void updateRejectsUnknownCodeAndDisabledDefault() {
        Organisation organisation = org("en,ar", "en");

        ApiException unknown = assertThrows(ApiException.class,
                () -> service.validateForUpdate(organisation, List.of("en", "de"), null));
        assertEquals("LANGUAGE_INVALID", unknown.code());

        ApiException disabledDefault = assertThrows(ApiException.class,
                () -> service.validateForUpdate(organisation, List.of("en"), "ar"));
        assertEquals("LANGUAGE_INVALID", disabledDefault.code());

        // Null arguments keep the current config.
        var unchanged = service.validateForUpdate(organisation, null, null);
        assertEquals(List.of("en", "ar"), unchanged.allowedLanguages());
    }

    @Test
    void emptyRequestedListClearsTheSubset() {
        Organisation organisation = org("ar", null);
        var validated = service.validateForUpdate(organisation, List.of(), null);
        assertEquals(List.of("en", "es", "fr", "ar"), validated.allowedLanguages());
        assertTrue(validated.allowedLanguages().contains("en"));
    }
}
