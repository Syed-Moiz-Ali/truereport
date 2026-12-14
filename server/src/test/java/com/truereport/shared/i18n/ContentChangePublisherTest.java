package com.truereport.shared.i18n;

import com.truereport.shared.i18n.ContentTranslationStore.TranslationRow;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;

import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;

/**
 * FULLTEST F2 (shared/i18n): ContentChangePublisher change detection —
 * authored writes, canonical-changed fan-out with exclusions, STALE marking
 * vs the AUTHORED never-overwrite guard, blank-body rows, and deleteAll.
 * Stores are Mockito doubles; the publisher's branching is the unit under
 * test.
 */
class ContentChangePublisherTest {

    private ContentTranslationStore translations;
    private TranslationJobStore jobs;
    private LanguageCatalog languages;
    private ContentTranslationService service;
    private ContentChangePublisher publisher;

    @BeforeEach
    void setUp() {
        translations = Mockito.mock(ContentTranslationStore.class);
        jobs = Mockito.mock(TranslationJobStore.class);
        languages = Mockito.mock(LanguageCatalog.class);
        service = Mockito.mock(ContentTranslationService.class);
        Mockito.when(languages.defaultLanguage()).thenReturn("en");
        Mockito.when(languages.normalize(Mockito.anyString())).thenAnswer(invocation -> {
            String value = invocation.getArgument(0);
            return value == null ? null : value.trim().toLowerCase(java.util.Locale.ROOT);
        });
        Mockito.when(service.hash(Mockito.anyString())).thenReturn("H");
        publisher = new ContentChangePublisher(translations, jobs, languages, service);
    }

    private static TranslationRow row(String lang, String body, String origin, String sourceHash) {
        return new TranslationRow("item-1", "label", lang, body, origin, "REVIEWED", "en", sourceHash, "fake");
    }

    @Test
    void fieldChangedSkipsDefaultAndCurrentRows() {
        Mockito.when(translations.findForField("ITEM", "item-1", "label")).thenReturn(List.of(
                row("es", "Freno", "MACHINE", "H"),          // current: hash matches
                row("fr", "Frein", "MACHINE", "OLD-HASH")));  // stale: hash moved
        Mockito.when(translations.liveLanguages()).thenReturn(List.of("en", "es", "fr"));

        publisher.fieldChanged("ITEM", "item-1", "label", "Brake pad");

        Mockito.verify(translations, Mockito.never()).updateStatus(eq("ITEM"), eq("item-1"), eq("label"), eq("en"), Mockito.anyString());
        Mockito.verify(translations, Mockito.never()).updateStatus(eq("ITEM"), eq("item-1"), eq("label"), eq("es"), Mockito.anyString());
        Mockito.verify(translations).updateStatus("ITEM", "item-1", "label", "fr", "STALE");
        Mockito.verify(jobs, Mockito.never()).enqueue(eq("ITEM"), eq("item-1"), eq("label"), eq("es"), Mockito.anyString());
        Mockito.verify(jobs).enqueue("ITEM", "item-1", "label", "fr", TranslationJobStore.FROM_CANONICAL);
        Mockito.verify(service).invalidate("ITEM", "item-1");
    }

    @Test
    void fieldChangedEnqueuesMissingRowsWithoutStaleMarking() {
        Mockito.when(translations.findForField("ITEM", "item-1", "label")).thenReturn(List.of());
        Mockito.when(translations.liveLanguages()).thenReturn(List.of("en", "es"));

        publisher.fieldChanged("ITEM", "item-1", "label", "Brake pad");

        Mockito.verify(translations, Mockito.never()).updateStatus(Mockito.anyString(), Mockito.anyString(),
                Mockito.anyString(), Mockito.anyString(), Mockito.anyString());
        Mockito.verify(jobs).enqueue("ITEM", "item-1", "label", "es", TranslationJobStore.FROM_CANONICAL);
        Mockito.verify(service).invalidate("ITEM", "item-1");
    }

    @Test
    void fieldChangedNeverOverwritesAuthoredRows() {
        Mockito.when(translations.findForField("ITEM", "item-1", "label")).thenReturn(List.of(
                row("es", "Manual", "AUTHORED", "OLD-HASH")));
        Mockito.when(translations.liveLanguages()).thenReturn(List.of("en", "es"));

        publisher.fieldChanged("ITEM", "item-1", "label", "Brake pad");

        Mockito.verify(translations).updateStatus("ITEM", "item-1", "label", "es", "STALE");
        Mockito.verify(jobs, Mockito.never()).enqueue(eq("ITEM"), eq("item-1"), eq("label"), eq("es"), Mockito.anyString());
    }

    @Test
    void fieldChangedBlankBodyRowIsNotCurrent() {
        Mockito.when(translations.findForField("ITEM", "item-1", "label")).thenReturn(List.of(
                row("es", "  ", null, "H")));
        Mockito.when(translations.liveLanguages()).thenReturn(List.of("es"));

        publisher.fieldChanged("ITEM", "item-1", "label", "Brake pad");

        Mockito.verify(translations).updateStatus("ITEM", "item-1", "label", "es", "STALE");
        Mockito.verify(jobs).enqueue("ITEM", "item-1", "label", "es", TranslationJobStore.FROM_CANONICAL);
    }

    @Test
    void authoredStoresVerbatimAndEnqueuesToCanonical() {
        publisher.authored("ITEM", "item-1", "label", " ES ", "Freno");

        Mockito.verify(translations).upsert(eq("ITEM"), eq("item-1"), eq("label"), eq("es"), eq("Freno"),
                eq("AUTHORED"), eq("REVIEWED"), eq("es"), eq("H"), isNull(), isNull());
        Mockito.verify(translations).markCanonicalStale("ITEM", "item-1", "label", "en");
        Mockito.verify(jobs).enqueue("ITEM", "item-1", "label", "es", TranslationJobStore.TO_CANONICAL);
        Mockito.verify(service).invalidate("ITEM", "item-1");
    }

    @Test
    void authoredNullTextStoresEmptyBody() {
        publisher.authored("ITEM", "item-1", "label", "es", null);

        Mockito.verify(translations).upsert(eq("ITEM"), eq("item-1"), eq("label"), eq("es"), eq(""),
                eq("AUTHORED"), eq("REVIEWED"), eq("es"), eq("H"), isNull(), isNull());
    }

    @Test
    void canonicalChangedSkipsDefaultAndExcludedLanguage() {
        Mockito.when(translations.findForField("ITEM", "item-1", "label")).thenReturn(List.of(
                row("es", "Freno", "MACHINE", "H"),
                row("de", "Bremse", "MACHINE", "OLD-HASH")));
        Mockito.when(translations.liveLanguages()).thenReturn(List.of("en", "es", "fr", "de"));

        publisher.canonicalChanged("ITEM", "item-1", "label", "Brake pad", " FR ");

        // fr excluded explicitly, en is the default, es is current.
        Mockito.verify(jobs, Mockito.never()).enqueue(eq("ITEM"), eq("item-1"), eq("label"), eq("fr"), Mockito.anyString());
        Mockito.verify(jobs, Mockito.never()).enqueue(eq("ITEM"), eq("item-1"), eq("label"), eq("en"), Mockito.anyString());
        Mockito.verify(jobs, Mockito.never()).enqueue(eq("ITEM"), eq("item-1"), eq("label"), eq("es"), Mockito.anyString());
        Mockito.verify(translations).updateStatus("ITEM", "item-1", "label", "de", "STALE");
        Mockito.verify(jobs).enqueue("ITEM", "item-1", "label", "de", TranslationJobStore.FROM_CANONICAL);
        Mockito.verify(service).invalidate("ITEM", "item-1");
    }

    @Test
    void deleteAllCleansRowsJobsAndCache() {
        publisher.deleteAll("ITEM", "item-1");

        Mockito.verify(translations).deleteAll("ITEM", "item-1");
        Mockito.verify(jobs).deleteAll("ITEM", "item-1");
        Mockito.verify(service).invalidate("ITEM", "item-1");
    }
}
