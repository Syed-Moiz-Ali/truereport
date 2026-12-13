package com.truereport.shared.i18n;

import com.truereport.shared.error.ApiException;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * FIX.1 / A-FF-03: an empty backfill scope must be rejected instead of
 * fanning out to every language x entity type (the AUDIT.1 run enqueued
 * 11,551 jobs from a `{}` body). One explicit dimension is enough to run.
 */
class ContentBackfillGuardTest {

    private final ContentTranslationStore translations = mock(ContentTranslationStore.class);
    private final TranslationJobStore jobs = mock(TranslationJobStore.class);
    private final ContentSourceCatalog sources = mock(ContentSourceCatalog.class);
    private final LanguageCatalog languages = mock(LanguageCatalog.class);
    private final ContentBackfillService backfill =
            new ContentBackfillService(translations, jobs, sources, languages,
                    mock(ContentTranslationService.class));

    @Test
    void emptyScopeIsRejected400() {
        ApiException e = assertThrows(ApiException.class,
                () -> backfill.backfill(null, null, false));
        assertEquals(HttpStatus.BAD_REQUEST, e.status());
        assertEquals("BACKFILL_SCOPE_REQUIRED", e.code());
    }

    @Test
    void blankScopeIsRejected400() {
        ApiException e = assertThrows(ApiException.class,
                () -> backfill.backfill(List.of(" "), List.of(""), true));
        assertEquals(HttpStatus.BAD_REQUEST, e.status());
        assertEquals("BACKFILL_SCOPE_REQUIRED", e.code());
    }

    @Test
    void emptyListsAreRejected400() {
        assertThrows(ApiException.class, () -> backfill.backfill(List.of(), List.of(), false));
    }

    @Test
    void explicitLanguageScopeRuns() {
        when(languages.normalize("es")).thenReturn("es");
        when(languages.isSupported("es")).thenReturn(true);
        when(languages.defaultLanguage()).thenReturn("en");
        when(sources.isKnownEntityType("ITEM")).thenReturn(true);
        when(translations.fields(any())).thenReturn(List.of());

        ContentBackfillService.Result result = backfill.backfill(List.of("es"), List.of("ITEM"), true);
        assertEquals(List.of("es"), result.languages());
        assertEquals(List.of("ITEM"), result.entityTypes());
        assertEquals(0, result.enqueued());
    }

    @Test
    void explicitEntityTypeScopeDefaultsLanguages() {
        when(sources.isKnownEntityType("ITEM")).thenReturn(true);
        when(translations.liveLanguages()).thenReturn(List.of("en", "es"));
        when(languages.defaultLanguage()).thenReturn("en");
        when(translations.fields(any())).thenReturn(List.of());

        ContentBackfillService.Result result = backfill.backfill(null, List.of("ITEM"), true);
        assertEquals(List.of("es"), result.languages());
        assertEquals(List.of("ITEM"), result.entityTypes());
    }
}
