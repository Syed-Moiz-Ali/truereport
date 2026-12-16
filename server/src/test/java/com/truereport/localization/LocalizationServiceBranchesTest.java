package com.truereport.localization;

import com.truereport.localization.api.LanguageDtos.BacklogGroupDto;
import com.truereport.localization.api.LanguageDtos.LanguageBacklogDto;
import com.truereport.localization.api.LanguageDtos.LanguageDto;
import com.truereport.localization.api.LanguageDtos.LanguageRefDto;
import com.truereport.localization.api.LanguageDtos.TranslationItemDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.LanguageCatalog;
import com.truereport.shared.i18n.TranslationReviewGate;
import com.truereport.tenancy.OrganisationLanguageService;
import com.truereport.tenancy.OrganisationLanguageService.OrgLanguageConfig;
import com.truereport.uimessages.LanguageRegistryWriter;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;

/**
 * FULLTEST F2 (localization): LocalizationService branches the HTTP-level
 * suite never reaches — the whole goLive() lifecycle (gate refusal, lost
 * update, known-language naming), me()/setMyLanguage preference resolution
 * incl. inactive fallbacks, long native-name and bad-direction validation,
 * retire races, and the catalog-default canonical fallback.
 */
class LocalizationServiceBranchesTest {

    private LanguageRepository languages;
    private TranslationBacklogService backlog;
    private LanguageCatalog languageCatalog;
    private TranslationReviewGate reviewGate;
    private LanguageRegistryWriter registryWriter;
    private WellKnownLanguages knownLanguages;
    private OrganisationLanguageService organisationLanguages;
    private LocalizationService service;

    private static LanguageDto dto(String code, boolean active, boolean isDefault, String status) {
        return new LanguageDto(code, "Native-" + code, "ltr", active, isDefault, 1, status);
    }

    @BeforeEach
    void setUp() {
        languages = Mockito.mock(LanguageRepository.class);
        backlog = Mockito.mock(TranslationBacklogService.class);
        languageCatalog = Mockito.mock(LanguageCatalog.class);
        reviewGate = Mockito.mock(TranslationReviewGate.class);
        registryWriter = Mockito.mock(LanguageRegistryWriter.class);
        knownLanguages = Mockito.mock(WellKnownLanguages.class);
        organisationLanguages = Mockito.mock(OrganisationLanguageService.class);
        Mockito.when(languages.defaultCode()).thenReturn("en");
        Mockito.when(organisationLanguages.config(Mockito.any())).thenReturn(
                new OrgLanguageConfig(List.of("en", "ar", "es", "fr"), "en"));
        Mockito.when(organisationLanguages.resolveForUser(Mockito.any(), Mockito.any()))
                .thenAnswer(invocation -> {
                    String preference = invocation.getArgument(0);
                    return preference == null || preference.isBlank() ? "en" : preference;
                });
        service = new LocalizationService(languages, backlog, languageCatalog, reviewGate,
                registryWriter, knownLanguages, organisationLanguages);
    }

    // ------------------------------------------------------------- goLive

    @Test
    void goLiveUnknownLanguageIsNotFound() {
        Mockito.when(languages.find("qq")).thenReturn(Optional.empty());
        ApiException error = assertThrows(ApiException.class, () -> service.goLive("qq"));
        assertEquals(404, error.status().value());
    }

    @Test
    void goLiveGateRefusalPropagatesBeforeAnyWrite() {
        Mockito.when(languages.find("qq")).thenReturn(Optional.of(dto("qq", true, false, "DRAFT")));
        Mockito.doThrow(ApiException.unprocessable("LANGUAGE_NOT_READY", "not ready"))
                .when(reviewGate).assertLanguageReady("qq");

        ApiException error = assertThrows(ApiException.class, () -> service.goLive(" QQ "));
        assertEquals("LANGUAGE_NOT_READY", error.code());
        Mockito.verify(languages, Mockito.never()).updateStatus(anyString(), anyString(), Mockito.anyBoolean());
        Mockito.verify(languageCatalog, Mockito.never()).register(anyString());
    }

    @Test
    void goLiveLostUpdateIsNotFound() {
        Mockito.when(languages.find("qq")).thenReturn(Optional.of(dto("qq", true, false, "DRAFT")));
        Mockito.when(languages.updateStatus("qq", "LIVE", true)).thenReturn(0);

        ApiException error = assertThrows(ApiException.class, () -> service.goLive("qq"));
        assertEquals(404, error.status().value());
        Mockito.verify(languageCatalog, Mockito.never()).register(anyString());
    }

    @Test
    void goLiveRegistersWithKnownLanguageNameWhenAvailable() {
        LanguageDto setup = dto("qq", true, false, "DRAFT");
        LanguageDto live = dto("qq", true, false, "LIVE");
        Mockito.when(languages.find("qq")).thenReturn(Optional.of(setup), Optional.of(live));
        Mockito.when(languages.updateStatus("qq", "LIVE", true)).thenReturn(1);
        Mockito.when(knownLanguages.find("qq")).thenReturn(Optional.of(
                new WellKnownLanguages.KnownLanguage("qq", "Qqish", "Qq-native", "ltr")));

        LanguageDto result = service.goLive("qq");
        assertEquals("LIVE", result.status());
        Mockito.verify(languageCatalog).register("qq");
        Mockito.verify(registryWriter).register("qq", "Qqish", "Native-qq", "ltr");
    }

    @Test
    void goLiveFallsBackToNativeNameWhenLanguageUnknown() {
        LanguageDto setup = dto("zz", true, false, "DRAFT");
        Mockito.when(languages.find("zz")).thenReturn(Optional.of(setup), Optional.of(setup));
        Mockito.when(languages.updateStatus("zz", "LIVE", true)).thenReturn(1);
        Mockito.when(knownLanguages.find("zz")).thenReturn(Optional.empty());

        service.goLive("zz");
        Mockito.verify(registryWriter).register("zz", "Native-zz", "Native-zz", "ltr");
    }

    // ------------------------------------------------------- create guards

    @Test
    void createRejectsOverlongNativeNameAndBadDirection() {
        ApiException nameError = assertThrows(ApiException.class,
                () -> service.createLanguage("qq", "x".repeat(81), "ltr"));
        assertEquals(422, nameError.status().value());
        assertEquals("LANGUAGE_INVALID", nameError.code());

        ApiException directionError = assertThrows(ApiException.class,
                () -> service.createLanguage("qq", "Qq", "sideways"));
        assertEquals("LANGUAGE_INVALID", directionError.code());
    }

    @Test
    void createDefaultsBlankDirectionToLtrAndBlankNameToCode() {
        Mockito.when(languages.find("qq")).thenReturn(Optional.empty(),
                Optional.of(dto("qq", true, false, "DRAFT")));
        Mockito.when(languages.maxSortOrder()).thenReturn(4);

        var result = service.createLanguage("qq", " ", null);
        assertTrue(result.created());
        Mockito.verify(languages).insert(eq("qq"), eq("qq"), eq("ltr"), eq(5));
        Mockito.verify(languageCatalog).register("qq");
        Mockito.verify(registryWriter, Mockito.never()).register(Mockito.anyString(), Mockito.anyString(),
                Mockito.anyString(), Mockito.anyString());
    }

    // ------------------------------------------------------------- retire

    @Test
    void retireBlankCodeIsNotFound() {
        ApiException error = assertThrows(ApiException.class, () -> service.retireLanguage("  "));
        assertEquals(404, error.status().value());
        ApiException nullError = assertThrows(ApiException.class, () -> service.retireLanguage(null));
        assertEquals(404, nullError.status().value());
    }

    @Test
    void retireLostRaceIsNotFound() {
        Mockito.when(languages.find("qq")).thenReturn(Optional.of(dto("qq", true, false, "LIVE")));
        Mockito.when(languages.retire("qq")).thenReturn(0);

        ApiException error = assertThrows(ApiException.class, () -> service.retireLanguage("qq"));
        assertEquals(404, error.status().value());
        Mockito.verify(languageCatalog, Mockito.never()).unregister(anyString());
    }

    @Test
    void retireAlreadyRetiredSkipsUpdateButStillUnregisters() {
        LanguageDto retired = dto("qq", false, false, "RETIRED");
        Mockito.when(languages.find("qq")).thenReturn(Optional.of(retired));

        LanguageDto result = service.retireLanguage("qq");
        assertEquals("RETIRED", result.status());
        Mockito.verify(languages, Mockito.never()).retire(anyString());
        Mockito.verify(languageCatalog).unregister("qq");
        Mockito.verify(registryWriter).unregister("qq");
    }

    // ------------------------------------------------------------ me()

    @Test
    void meUsesActiveLivePreference() {
        Mockito.when(languages.preferredLanguage("u1")).thenReturn(Optional.of("es"));
        Mockito.when(languages.find("es")).thenReturn(Optional.of(
                new LanguageDto("es", "Español", "ltr", true, false, 1, "LIVE")));

        var me = service.me("u1");
        assertEquals("es", me.language());
        assertEquals("en", me.fallback());
    }

    @Test
    void meFallsBackToDefaultWhenPreferenceInactiveOrMissing() {
        // Preferred row exists but is retired: fall through to the default.
        Mockito.when(languages.preferredLanguage("u1")).thenReturn(Optional.of("qq"));
        Mockito.when(languages.find("qq")).thenReturn(Optional.of(dto("qq", false, false, "RETIRED")));
        Mockito.when(languages.find("en")).thenReturn(Optional.of(
                new LanguageDto("en", "English", "ltr", true, true, 0, "LIVE")));

        var me = service.me("u1");
        assertEquals("en", me.language());
        assertEquals("ltr", me.direction());
    }

    @Test
    void meUsesFallbackCodeAndLtrWhenNothingIsSelectable() {
        Mockito.when(languages.preferredLanguage("u1")).thenReturn(Optional.empty());
        Mockito.when(languages.find("en")).thenReturn(Optional.of(dto("en", false, true, "RETIRED")));

        var me = service.me("u1");
        assertEquals("en", me.language(), reasonFallbackIsStillTheCanonicalCode());
        assertEquals("ltr", me.direction());
        assertEquals("en", me.fallback());
    }

    private static String reasonFallbackIsStillTheCanonicalCode() {
        return "canonical fallback code is reported even with no live row";
    }

    @Test
    void meUsesCatalogDefaultWhenRepositoryHasNone() {
        Mockito.when(languages.defaultCode()).thenReturn(" ");
        Mockito.when(languageCatalog.defaultLanguage()).thenReturn("en");
        Mockito.when(languages.preferredLanguage("u1")).thenReturn(Optional.empty());
        Mockito.when(languages.find("en")).thenReturn(Optional.of(
                new LanguageDto("en", "English", "ltr", true, true, 0, "LIVE")));

        var me = service.me("u1");
        assertEquals("en", me.language());
        assertEquals("en", me.fallback());
    }

    // ------------------------------------------------------- setMyLanguage

    @Test
    void setMyLanguageRejectsBlankAndInactive() {
        ApiException blank = assertThrows(ApiException.class, () -> service.setMyLanguage("u1", " "));
        assertEquals(422, blank.status().value());

        Mockito.when(languages.find("qq")).thenReturn(Optional.of(dto("qq", true, false, "DRAFT")));
        ApiException setup = assertThrows(ApiException.class, () -> service.setMyLanguage("u1", "qq"));
        assertEquals("LANGUAGE_INACTIVE", setup.code());

        Mockito.when(languages.find("zz")).thenReturn(Optional.empty());
        ApiException missing = assertThrows(ApiException.class, () -> service.setMyLanguage("u1", "zz"));
        assertEquals("LANGUAGE_INACTIVE", missing.code());
        Mockito.verify(languages, Mockito.never()).savePreference(anyString(), anyString());
    }

    @Test
    void setMyLanguageSavesPreferenceForLiveLanguage() {
        Mockito.when(languages.find("es")).thenReturn(Optional.of(
                new LanguageDto("es", "Español", "ltr", true, false, 1, "LIVE")));

        var me = service.setMyLanguage("u1", " ES ");
        assertEquals("es", me.language());
        assertEquals("en", me.fallback());
        Mockito.verify(languages).savePreference("u1", "es");
    }

    // ------------------------------------------------------------- coverage

    @Test
    void coverageSkipsUnknownEntityGroupsAndCountsMissing() {
        LanguageDto live = new LanguageDto("es", "Español", "ltr", true, false, 1, "LIVE");
        LanguageDto fallback = new LanguageDto("en", "English", "ltr", true, true, 0, "LIVE");
        Mockito.when(languages.findLive()).thenReturn(List.of(fallback, live));

        TranslationItemDto itemMissing = new TranslationItemDto("ITEM", "i1", "BRK-01", "label",
                "Brake", null, "MISSING", null);
        TranslationItemDto itemApproved = new TranslationItemDto("ITEM", "i2", "BRK-02", "label",
                "Tyre", "Neumático", "APPROVED", null);
        var group = new BacklogGroupDto("ITEM", 2, 1, List.of(itemMissing, itemApproved));
        var unknownGroup = new BacklogGroupDto("WIDGET", 7, 0, List.of(itemMissing));
        Mockito.when(backlog.backlog("es")).thenReturn(new LanguageBacklogDto(
                new LanguageRefDto("es", "LIVE"), 0, 0, 0, List.of(group, unknownGroup)));

        var coverage = service.coverage();
        assertEquals(List.of("en", "es"), coverage.languages());
        assertEquals(2, coverage.namespaces().get("master.items").total());
        assertEquals(List.of("es:BRK-01"), coverage.namespaces().get("master.items").missing());
        assertEquals(0, coverage.namespaces().get("master.categories").total());
    }
}
