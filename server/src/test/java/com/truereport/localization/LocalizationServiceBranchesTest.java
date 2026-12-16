package com.truereport.localization;

import com.truereport.localization.api.LanguageDtos.BacklogGroupDto;
import com.truereport.localization.api.LanguageDtos.LanguageBacklogDto;
import com.truereport.localization.api.LanguageDtos.LanguageDto;
import com.truereport.localization.api.LanguageDtos.LanguageRefDto;
import com.truereport.localization.api.LanguageDtos.TranslationItemDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.LanguageCatalog;
import com.truereport.tenancy.OrganisationLanguageService;
import com.truereport.tenancy.OrganisationLanguageService.OrgLanguageConfig;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.anyString;

/**
 * FULLTEST F2 (localization): LocalizationService branches the HTTP-level
 * suite never reaches - me()/setMyLanguage preference resolution incl.
 * inactive fallbacks, the catalog-default canonical fallback and the content
 * coverage aggregation. L5-01 removed the language create/retire/go-live
 * lifecycle this suite used to cover.
 */
class LocalizationServiceBranchesTest {

    private LanguageRepository languages;
    private TranslationBacklogService backlog;
    private LanguageCatalog languageCatalog;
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
        organisationLanguages = Mockito.mock(OrganisationLanguageService.class);
        Mockito.when(languages.defaultCode()).thenReturn("en");
        Mockito.when(organisationLanguages.config(Mockito.any())).thenReturn(
                new OrgLanguageConfig(List.of("en", "ar", "es", "fr"), "en"));
        Mockito.when(organisationLanguages.resolveForUser(Mockito.any(), Mockito.any()))
                .thenAnswer(invocation -> {
                    String preference = invocation.getArgument(0);
                    return preference == null || preference.isBlank() ? "en" : preference;
                });
        service = new LocalizationService(languages, backlog, languageCatalog,
                organisationLanguages);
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
