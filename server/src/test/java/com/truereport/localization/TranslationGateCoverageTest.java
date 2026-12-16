package com.truereport.localization;

import com.truereport.localization.api.LanguageDtos.LanguageDto;
import com.truereport.shared.i18n.ContentSourceCatalog;
import com.truereport.shared.i18n.ContentTranslationService;
import com.truereport.shared.i18n.ContentTranslationStore;
import com.truereport.shared.i18n.ContentTranslationStore.TranslationRow;
import com.truereport.shared.i18n.TranslationReviewRequiredException;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * L3-02 publish coverage gate: per-language coverage = REVIEWED and
 * hash-matching fields / gate fields, blocked below the configured threshold.
 */
class TranslationGateCoverageTest {

    private final JdbcTemplate jdbc = mock(JdbcTemplate.class);
    private final LanguageRepository languages = mock(LanguageRepository.class);
    private final ContentTranslationStore store = mock(ContentTranslationStore.class);
    private final ContentSourceCatalog sources = mock(ContentSourceCatalog.class);
    private final ContentTranslationService service = mock(ContentTranslationService.class);

    private TranslationGate gate(int threshold) {
        return new TranslationGate(jdbc, languages, store, sources, service, threshold);
    }

    private void liveLanguages(String... codes) {
        when(languages.defaultCode()).thenReturn("en");
        when(languages.findLive()).thenReturn(Arrays.stream(codes)
                .map(code -> new LanguageDto(code, code, "ltr", true, false, 0, "LIVE"))
                .toList());
        for (String code : codes) {
            if (!"en".equals(code)) {
                when(jdbc.queryForObject(anyString(), eq(Integer.class), eq(code))).thenReturn(1);
            }
        }
    }

    private void source(String field, String text) {
        when(sources.source(eq("CATEGORY"), eq("cat-1"), eq(field), eq("en"))).thenReturn(text);
    }

    private void rows(TranslationRow... rows) {
        when(store.findMany(eq("CATEGORY"), any(), any(), any())).thenReturn(List.of(rows));
    }

    private TranslationRow row(String field, String lang, String status, String hash) {
        return new TranslationRow("cat-1", field, lang, "Translated", "AUTHORED", status,
                "en", hash, null);
    }

    @Test
    void thresholdHundredBlocksMissingLanguageWithCoverage() {
        liveLanguages("en", "es");
        when(service.hash(anyString())).thenAnswer(call -> "h:" + call.getArgument(0));
        source("name", "Category");
        rows();

        List<TranslationReviewRequiredException.Issue> issues =
                gate(100).overlayIssues("CATEGORY", "cat-1", List.of("name"));

        assertEquals(1, issues.size());
        TranslationReviewRequiredException.Issue issue = issues.get(0);
        assertEquals("es", issue.lang());
        assertEquals("name", issue.field());
        assertEquals("MISSING", issue.reason());
        assertEquals(0, issue.covered());
        assertEquals(1, issue.required());
        assertThrows(TranslationReviewRequiredException.class,
                () -> gate(100).requireOverlaysApproved("CATEGORY", "cat-1", List.of("name")));
    }

    @Test
    void thresholdFiftyPassesAtHalfCoverage() {
        liveLanguages("en", "es");
        when(service.hash(anyString())).thenAnswer(call -> "h:" + call.getArgument(0));
        source("name", "Category");
        source("description", "Description");
        rows(row("name", "es", "REVIEWED", "h:Category"));

        assertTrue(gate(50).overlayIssues("CATEGORY", "cat-1",
                List.of("name", "description")).isEmpty());
        assertTrue(gate(50).overlaysApproved("CATEGORY", "cat-1",
                List.of("name", "description")));
        assertFalse(gate(51).overlayIssues("CATEGORY", "cat-1",
                List.of("name", "description")).isEmpty());
        assertFalse(gate(100).overlaysApproved("CATEGORY", "cat-1",
                List.of("name", "description")));
    }

    @Test
    void thresholdZeroDisablesTheGate() {
        liveLanguages("en", "es");
        rows();

        assertTrue(gate(0).overlayIssues("CATEGORY", "cat-1", List.of("name")).isEmpty());
        assertTrue(gate(0).overlaysApproved("CATEGORY", "cat-1"));
    }

    @Test
    void fullyReviewedMatchingLanguagesPass() {
        liveLanguages("en", "es", "ar");
        when(service.hash(anyString())).thenAnswer(call -> "h:" + call.getArgument(0));
        source("name", "Category");
        rows(row("name", "es", "REVIEWED", "h:Category"),
                row("name", "ar", "REVIEWED", "h:Category"));

        assertTrue(gate(100).overlayIssues("CATEGORY", "cat-1", List.of("name")).isEmpty());
    }

    @Test
    void hashMismatchCountsUncovered() {
        liveLanguages("en", "es");
        when(service.hash(anyString())).thenAnswer(call -> "h:" + call.getArgument(0));
        source("name", "Category");
        rows(row("name", "es", "REVIEWED", "h:OldCategory"));

        List<TranslationReviewRequiredException.Issue> issues =
                gate(100).overlayIssues("CATEGORY", "cat-1", List.of("name"));

        assertEquals(1, issues.size());
        assertEquals("STALE", issues.get(0).reason());
        assertEquals(0, issues.get(0).covered());
        assertEquals(1, issues.get(0).required());
    }

    @Test
    void legacyRowWithoutHashStaysCovered() {
        liveLanguages("en", "es");
        when(service.hash(anyString())).thenAnswer(call -> "h:" + call.getArgument(0));
        source("name", "Category");
        rows(row("name", "es", "REVIEWED", null));

        assertTrue(gate(100).overlayIssues("CATEGORY", "cat-1", List.of("name")).isEmpty());
    }

    @Test
    void noLiveExtendedLanguagesPasses() {
        liveLanguages("en");
        rows();

        assertTrue(gate(100).overlayIssues("CATEGORY", "cat-1", List.of("name")).isEmpty());
    }

    @Test
    void blankSourceFieldsAreNotRequired() {
        liveLanguages("en", "es");
        when(service.hash(anyString())).thenAnswer(call -> "h:" + call.getArgument(0));
        source("name", "Category");
        source("description", "  ");
        rows(row("name", "es", "REVIEWED", "h:Category"));

        assertTrue(gate(100).overlayIssues("CATEGORY", "cat-1",
                List.of("name", "description")).isEmpty());
    }

    @Test
    void onlyLanguagesBelowThresholdContributeBlockers() {
        liveLanguages("en", "es", "fr");
        when(service.hash(anyString())).thenAnswer(call -> "h:" + call.getArgument(0));
        source("name", "Category");
        rows(row("name", "es", "REVIEWED", "h:Category"));

        List<TranslationReviewRequiredException.Issue> issues =
                gate(100).overlayIssues("CATEGORY", "cat-1", List.of("name"));

        assertEquals(1, issues.size());
        assertEquals("fr", issues.get(0).lang());
    }
}
