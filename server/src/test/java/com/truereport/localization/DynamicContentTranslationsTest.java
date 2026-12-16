package com.truereport.localization;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentSourceCatalog;
import com.truereport.shared.i18n.ContentTranslationStore;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * FULLTEST F2 (localization): DynamicContentTranslations overlay logic —
 * view/viewMany merging with blank-row skipping, resolve fallbacks,
 * saveOverlays guards (unknown field/language, default language, blank
 * deletes) with PENDING_REVIEW persistence, legacy platform_translations
 * upsert, language guards, and mergeLegacy fold-in rules.
 */
@SuppressWarnings("unchecked")
class DynamicContentTranslationsTest {

    private final JdbcTemplate jdbc = Mockito.mock(JdbcTemplate.class);
    private final LanguageRepository languages = Mockito.mock(LanguageRepository.class);
    private final ContentTranslationStore contentStore = Mockito.mock(ContentTranslationStore.class);
    private final ContentSourceCatalog sources = Mockito.mock(ContentSourceCatalog.class);

    private DynamicContentTranslations service() {
        return new DynamicContentTranslations(jdbc, languages, contentStore, sources);
    }

    private void stubLanguages() {
        when(languages.defaultCode()).thenReturn("en");
    }

    private Map<String, Object> row(String field, String lang, String body) {
        Map<String, Object> row = new LinkedHashMap<>();
        row.put("field_name", field);
        row.put("lang", lang);
        row.put("body", body);
        return row;
    }

    @Test
    void viewMergesSourceAndSkipsBlankOrForeignRows() {
        stubLanguages();
        when(jdbc.queryForList(anyString(), any(Object[].class))).thenReturn(List.of(
                row("name", "es", "Nombre"),
                row("name", "fr", "  "),
                row("other", "es", "Ignored")));
        Map<String, String> sources = new LinkedHashMap<>();
        sources.put("name", "Name");
        sources.put("description", " ");

        Map<String, Map<String, String>> view = service().view("CATEGORY", "cat-1", sources);
        assertEquals("Name", view.get("name").get("en"));
        assertEquals("Nombre", view.get("name").get("es"));
        assertTrue(!view.get("name").containsKey("fr"), "blank overlay rows are skipped");
        assertTrue(view.get("description").isEmpty(), "blank source contributes no default entry");
        assertTrue(!view.containsKey("other"), "rows for unrequested fields are ignored");
    }

    @Test
    void viewManyGroupsByEntityAndField() {
        stubLanguages();
        Map<String, Object> r1 = row("name", "es", "Nombre");
        r1.put("entity_id", "cat-1");
        Map<String, Object> r2 = row("name", "fr", "Nom");
        r2.put("entity_id", "cat-2");
        Map<String, Object> blank = row("name", "es", "");
        blank.put("entity_id", "cat-1");
        when(jdbc.queryForList(anyString(), any(Object[].class))).thenReturn(List.of(r1, r2, blank));

        Map<String, Map<String, String>> byEntity = Map.of(
                "cat-1", Map.of("name", "Name1"),
                "cat-2", Map.of("name", "Name2"));
        var result = service().viewMany("CATEGORY", byEntity);
        assertEquals("Nombre", result.get("cat-1").get("name").get("es"));
        assertEquals("Nom", result.get("cat-2").get("name").get("fr"));
        assertEquals("Name1", result.get("cat-1").get("name").get("en"));
    }

    @Test
    void resolveFallsBackToSource() {
        stubLanguages();
        DynamicContentTranslations service = service();
        assertEquals("Source", service.resolve("CATEGORY", "c1", "name", "en", "Source"));
        assertEquals("Source", service.resolve("CATEGORY", "c1", "name", " ", "Source"));
        assertEquals("", service.resolve("CATEGORY", "c1", "name", "en", null));

        when(jdbc.query(anyString(), any(org.springframework.jdbc.core.RowMapper.class),
                any(Object[].class))).thenReturn(List.of("Traducido"));
        assertEquals("Traducido", service.resolve("CATEGORY", "c1", "name", "es", "Source"));

        when(jdbc.query(anyString(), any(org.springframework.jdbc.core.RowMapper.class),
                any(Object[].class))).thenReturn(List.of(" "));
        assertEquals("Source", service.resolve("CATEGORY", "c1", "name", "de", "Source"),
                "blank overlay falls back to source");
    }

    @Test
    void saveOverlaysPersistsReviewableRowsAndSkipsGuards() {
        stubLanguages();
        when(languages.find("es")).thenReturn(Optional.of(Mockito.mock(
                com.truereport.localization.api.LanguageDtos.LanguageDto.class)));
        when(languages.find("fr")).thenReturn(Optional.of(Mockito.mock(
                com.truereport.localization.api.LanguageDtos.LanguageDto.class)));
        when(languages.find("xx")).thenReturn(Optional.empty());
        when(sources.source("CATEGORY", "cat-1", "name", "en")).thenReturn("Name");

        DynamicContentTranslations service = service();
        service.saveOverlays("CATEGORY", "cat-1", null, "ACTIVE");
        service.saveOverlays("CATEGORY", "cat-1", Map.of(), "ACTIVE");
        service.saveOverlays("UNKNOWN_TYPE", "cat-1",
                Map.of("name", Map.of("es", "X")), "ACTIVE");
        verify(contentStore, never()).upsert(any(), any(), any(), any(), any(), any(), any(),
                any(), any(), any(), any());

        Map<String, Map<String, String>> translations = new LinkedHashMap<>();
        translations.put("bogusField", Map.of("es", "Ignored"));
        translations.put("name", new LinkedHashMap<>(Map.of(
                "en", "ShouldSkipDefault",
                "es", "Nombre",
                "fr", " ",
                "xx", "UnknownLang")));
        translations.put("description", null);
        service.saveOverlays("CATEGORY", "cat-1", translations, "ACTIVE");

        verify(contentStore).upsert(eq("CATEGORY"), eq("cat-1"), eq("name"), eq("es"),
                eq("Nombre"), eq("AUTHORED"), eq("PENDING_REVIEW"), eq("en"),
                any(String.class), eq(null), eq(null));
        verify(contentStore).delete("CATEGORY", "cat-1", "name", "fr");
        verify(contentStore, times(1)).upsert(any(), any(), any(), any(), any(), any(), any(),
                any(), any(), any(), any());
    }

    @Test
    void deleteAllAndPlatformTranslationsUpsert() {
        stubLanguages();
        DynamicContentTranslations service = service();
        service.deleteAll("CATEGORY", "cat-1");
        verify(contentStore).deleteAll("CATEGORY", "cat-1");
        verify(jdbc).update(contains("platform_translations"), eq("CATEGORY"), eq("cat-1"));
        Mockito.clearInvocations(jdbc);

        when(jdbc.update(anyString(), any(Object[].class))).thenReturn(0, 1);
        service.upsert("CATEGORY", "cat-1", "name", "es", "Nombre", "REVIEWED");
        verify(jdbc, times(2)).update(anyString(), any(Object[].class));

        Mockito.reset(jdbc);
        when(jdbc.update(anyString(), any(Object[].class))).thenReturn(1);
        service.upsert("CATEGORY", "cat-1", "name", "es", "Otro", "REVIEWED");
        verify(jdbc, times(1)).update(anyString(), any(Object[].class));
    }

    private static String contains(String fragment) {
        return org.mockito.ArgumentMatchers.contains(fragment);
    }

    @Test
    void languageGuardsAndEnglishSourceRequirement() {
        stubLanguages();
        DynamicContentTranslations service = service();
        assertEquals("en", service.defaultCode());
        when(languages.defaultCode()).thenReturn(" ");
        assertEquals("en", service.defaultCode(), "blank registry default falls back to en");
        when(languages.defaultCode()).thenReturn("en");

        ApiException blank = assertThrows(ApiException.class, () -> service.requireLanguage(" "));
        assertEquals("LANGUAGE_REQUIRED", blank.code());
        when(languages.find("xx")).thenReturn(Optional.empty());
        ApiException unknown = assertThrows(ApiException.class, () -> service.requireLanguage("xx"));
        assertEquals("LANGUAGE_UNKNOWN", unknown.code());
        when(languages.find("es")).thenReturn(Optional.of(Mockito.mock(
                com.truereport.localization.api.LanguageDtos.LanguageDto.class)));
        assertEquals("es", service.requireLanguage(" ES "));

        ApiException missing = assertThrows(ApiException.class,
                () -> service.requireEnglishSource("name", "  "));
        assertEquals("TRANSLATION_REQUIRED", missing.code());
        assertThrows(ApiException.class, () -> service.requireEnglishSource("name", null));
        service.requireEnglishSource("name", "Name");
    }

    @Test
    void mergeLegacyFoldsArabicWithoutOverwritingExplicit() {
        DynamicContentTranslations service = service();
        Map<String, Map<String, String>> explicit = new LinkedHashMap<>();
        explicit.put("name", new LinkedHashMap<>(Map.of("ar", "صريح", "es", "Nombre")));
        explicit.put("description", null);
        explicit.put(null, Map.of("ar", "ignored"));

        Map<String, String> legacy = new LinkedHashMap<>();
        legacy.put("name", "LegacyName");
        legacy.put("description", "LegacyDesc");
        legacy.put("blank", " ");
        legacy.put("nullText", null);

        var merged = service.mergeLegacy(explicit, legacy);
        assertEquals("صريح", merged.get("name").get("ar"), "explicit ar wins");
        assertEquals("LegacyDesc", merged.get("description").get("ar"), "legacy fills missing field");
        assertTrue(!merged.containsKey("blank"));
        assertTrue(!merged.containsKey("nullText"));
        assertTrue(!merged.containsKey(null));

        assertEquals(Map.of(), service.mergeLegacy(null, null));
        var onlyLegacy = service.mergeLegacy(null, Map.of("name", "  Trimmed  "));
        assertEquals("Trimmed", onlyLegacy.get("name").get("ar"));
    }

    @Test
    void sourceResolutionTrimsAndFallsBack() {
        stubLanguages();
        DynamicContentTranslations service = service();
        Map<String, Map<String, String>> translations = Map.of(
                "name", Map.of("en", "  English Name  ", "es", "Nombre"));
        assertEquals("English Name", service.source(translations, "name", "fallback"));
        assertEquals("fallback", service.source(translations, "missing", " fallback "));
        assertEquals("fallback", service.source(null, "name", "fallback"));
        assertEquals("", service.source(null, "name", null));
        assertEquals("fallback", service.source(Map.of("name", Map.of("en", " ")), "name", "fallback"));
    }

    @Test
    void markSourceChangedMarksEveryFieldAgainstItsNewSourceHash() {
        when(contentStore.markStaleWhereSourceChanged(any(), any(), any(), any()))
                .thenReturn(2, 0);
        DynamicContentTranslations service = service();
        int marked = service.markSourceChanged("ITEM", "iv-1",
                Map.of("label", "Brake pad", "instruction", "Check the pad"));

        verify(contentStore).markStaleWhereSourceChanged(eq("ITEM"), eq("iv-1"),
                eq("label"), any(String.class));
        verify(contentStore).markStaleWhereSourceChanged(eq("ITEM"), eq("iv-1"),
                eq("instruction"), any(String.class));
        assertEquals(2, marked, "returns the rows the store reported as newly stale");

        assertEquals(0, service.markSourceChanged("ITEM", "iv-1", null));
        assertEquals(0, service.markSourceChanged("ITEM", "iv-1", Map.of()));
        verify(contentStore, times(2)).markStaleWhereSourceChanged(any(), any(), any(), any());
    }

    @Test
    void markSourceChangedHashesExactlyLikeTheTranslationService() {
        when(contentStore.markStaleWhereSourceChanged(any(), any(), any(), any())).thenReturn(0);
        service().markSourceChanged("ITEM", "iv-1", Map.of("label", "Brake pad"));
        ArgumentCaptor<String> hash = ArgumentCaptor.forClass(String.class);
        verify(contentStore).markStaleWhereSourceChanged(eq("ITEM"), eq("iv-1"),
                eq("label"), hash.capture());
        assertEquals(new com.truereport.shared.i18n.ContentTranslationService(
                Mockito.mock(ContentTranslationStore.class),
                Mockito.mock(ContentSourceCatalog.class),
                Mockito.mock(com.truereport.shared.i18n.LanguageCatalog.class))
                .hash("Brake pad"), hash.getValue());
    }
}
