package com.truereport.localization;

import com.truereport.localization.api.LanguageDtos.LanguageDto;
import com.truereport.shared.i18n.ContentSourceCatalog;
import com.truereport.shared.i18n.ContentTranslationService;
import com.truereport.shared.i18n.ContentTranslationStore;
import com.truereport.shared.i18n.ContentTranslationStore.TranslationRow;
import com.truereport.shared.i18n.TranslationReviewRequiredException;
import com.truereport.shared.i18n.TranslationReviewRequiredException.Issue;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Blocks activation/publish of content while a non-default LIVE language does
 * not meet the configured translation coverage.
 *
 * <p>Reads the current localized content store ({@code content_translation});
 * a field is covered only when its row is {@code REVIEWED}, has a non-blank
 * body and still matches the current English source hash (the same rule the
 * read path uses to decide whether a translation may be served). Machine rows
 * waiting for a human decision ({@code PENDING_REVIEW}), stale rows and
 * missing rows are all uncovered.</p>
 *
 * <p>Coverage is {@code covered / required} per language, where
 * {@code required} is the number of gate fields whose English source is
 * non-blank. A language blocks the publish when its percentage is below
 * {@code truereport.translation.publish-coverage-threshold}
 * (env {@code TRANSLATION_PUBLISH_COVERAGE}, default {@code 100}, {@code 0}
 * disables the gate). A row without a stored source hash (legacy data) is
 * treated as covered so this gate never retroactively blocks content that the
 * status-only rule allowed; an explicit hash mismatch is stale and uncovered.
 * Languages without any reviewed translation are not gated at all
 * ({@link #liveExtendedLanguages()}).</p>
 */
@Service
public class TranslationGate {

    private final JdbcTemplate jdbc;
    private final LanguageRepository languages;
    private final ContentTranslationStore translations;
    private final ContentSourceCatalog sources;
    private final ContentTranslationService translationService;
    private final int coverageThreshold;

    public TranslationGate(JdbcTemplate jdbc, LanguageRepository languages,
                           ContentTranslationStore translations,
                           ContentSourceCatalog sources,
                           ContentTranslationService translationService,
                           @Value("${truereport.translation.publish-coverage-threshold:100}")
                           int coverageThreshold) {
        this.jdbc = jdbc;
        this.languages = languages;
        this.translations = translations;
        this.sources = sources;
        this.translationService = translationService;
        this.coverageThreshold = Math.max(0, Math.min(100, coverageThreshold));
    }

    public List<String> liveExtendedLanguages() {
        String defaultCode = languages.defaultCode();
        return languages.findLive().stream()
                .map(LanguageDto::code)
                .filter(code -> defaultCode == null || !code.equalsIgnoreCase(defaultCode))
                // A manifest language becomes a required gate only after its
                // first reviewed translation exists. This keeps newly added
                // manifest languages usable immediately while missing dynamic
                // translations continue to fall back to English.
                .filter(this::hasReviewedTranslations)
                .toList();
    }

    private boolean hasReviewedTranslations(String language) {
        Integer reviewed = jdbc.queryForObject("""
                SELECT COUNT(*) FROM content_translation
                WHERE lang = ? AND status = 'REVIEWED'
                """, Integer.class, language);
        return reviewed != null && reviewed > 0;
    }

    /** Creation is always allowed; activation/publish is gated. */
    public void requireNewContentAllowed(String contentLabel) {
        // Intentionally a no-op.
    }

    public boolean overlaysApproved(String entityType, String entityId, List<String> fields) {
        return overlayIssues(entityType, entityId, fields).isEmpty();
    }

    public boolean overlaysApproved(String entityType, String entityId) {
        return overlaysApproved(entityType, entityId,
                TranslationFieldRegistry.fieldsFor(entityType));
    }

    /**
     * True when the supplied request translations cover every LIVE extended
     * language for the field. Used to choose ACTIVE vs DRAFT at creation time.
     */
    public boolean translationProvidedForLive(java.util.Map<String, java.util.Map<String, String>> translations,
                                              String field) {
        List<String> extended = liveExtendedLanguages();
        if (extended.isEmpty()) {
            return true;
        }
        java.util.Map<String, String> values = translations == null ? null : translations.get(field);
        if (values == null) {
            return false;
        }
        for (String language : extended) {
            String text = values.get(language);
            if (text == null || text.isBlank()) {
                return false;
            }
        }
        return true;
    }

    /**
     * Requires every LIVE extended language to meet the configured coverage.
     *
     * <p>Failures are reported as the structured 409
     * {@code TRANSLATION_REVIEW_REQUIRED} issue list (each blocker carries the
     * language's {@code covered}/{@code required} counts) so the console can
     * open the Content review desk instead of showing a generic error.
     */
    public void requireOverlaysApproved(String entityType, String entityId, List<String> fields) {
        List<Issue> missing = overlayIssues(entityType, entityId, fields);
        if (!missing.isEmpty()) {
            throw new TranslationReviewRequiredException(missing);
        }
    }

    /**
     * FIX.3/D-FF-04: every missing/pending overlay issue for one entity,
     * without throwing — publish paths aggregate these across entities
     * (template + items, item + issue fields) into a single 409 response
     * listing all blockers at once. L3-02: a language only contributes its
     * blockers when its coverage is below the configured threshold.
     */
    public List<Issue> overlayIssues(String entityType, String entityId, List<String> fields) {
        List<Issue> issues = new ArrayList<>();
        List<String> extended = liveExtendedLanguages();
        if (extended.isEmpty() || fields == null || fields.isEmpty() || coverageThreshold == 0) {
            return issues;
        }
        String defaultLang = languages.defaultCode();
        if (defaultLang == null || defaultLang.isBlank()) {
            defaultLang = translationService.defaultLanguage();
        }
        Map<String, String> sourceHashByField = new LinkedHashMap<>();
        for (String field : fields) {
            String source = sources.source(entityType, entityId, field, defaultLang);
            if (source == null || source.isBlank()) {
                continue;
            }
            sourceHashByField.put(field, translationService.hash(source));
        }
        int required = sourceHashByField.size();
        if (required == 0) {
            return issues;
        }
        Map<String, TranslationRow> rowsByFieldAndLang = new LinkedHashMap<>();
        for (TranslationRow row : translations.findMany(entityType, List.of(entityId),
                sourceHashByField.keySet(), extended)) {
            rowsByFieldAndLang.put(row.field() + "|" + row.lang(), row);
        }
        for (String language : extended) {
            Map<String, String> uncovered = new LinkedHashMap<>();
            int covered = 0;
            for (Map.Entry<String, String> entry : sourceHashByField.entrySet()) {
                String state = uncoverState(
                        rowsByFieldAndLang.get(entry.getKey() + "|" + language),
                        entry.getValue());
                if (state == null) {
                    covered++;
                } else {
                    uncovered.put(entry.getKey(), state);
                }
            }
            if (covered * 100 < coverageThreshold * required) {
                for (Map.Entry<String, String> entry : uncovered.entrySet()) {
                    issues.add(new Issue(entityType, entityId, entry.getKey(), language,
                            entry.getValue(), covered, required));
                }
            }
        }
        return issues;
    }

    public void requireOverlaysApproved(String entityType, String entityId) {
        requireOverlaysApproved(entityType, entityId,
                TranslationFieldRegistry.fieldsFor(entityType));
    }

    /**
     * Null when the row is servable for this source hash, otherwise the reason
     * it is not ({@code MISSING}, the row status, or {@code STALE} on a hash
     * mismatch). Mirrors {@link ContentTranslationService}'s serving rule;
     * a legacy row with no stored hash is not provably stale and stays covered.
     */
    private static String uncoverState(TranslationRow row, String sourceHash) {
        if (row == null || row.body() == null || row.body().isBlank()) {
            return "MISSING";
        }
        if (!"REVIEWED".equals(row.status())) {
            return row.status() == null ? "MISSING" : row.status();
        }
        if (row.sourceHash() != null && !row.sourceHash().equals(sourceHash)) {
            return "STALE";
        }
        return null;
    }
}
