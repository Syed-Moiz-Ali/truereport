package com.truereport.reports;

import com.truereport.localization.LanguageRepository;
import com.truereport.localization.api.LanguageDtos.LanguageDto;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Page-chrome languages the public report link can switch between.
 *
 * <p>This reads the same live registry as {@code GET /api/v1/i18n/languages}:
 * every active, LIVE language in {@code platform_languages}, in registry order,
 * including languages created by Platform Admin at runtime. A report snapshot
 * always keeps its own content language; this catalog only controls the labels,
 * dates and layout direction of the public page.</p>
 */
@Component
public class ReportLanguageCatalog {

    private static final String DEFAULT_LANGUAGE = "en";

    private final LanguageRepository languages;

    public ReportLanguageCatalog(LanguageRepository languages) {
        this.languages = languages;
    }

    /** Live registry languages, in registry order. */
    public List<ReportLanguage> options() {
        List<ReportLanguage> options = new ArrayList<>();
        for (LanguageDto language : languages.findLive()) {
            String code = normalize(language.code());
            if (code.isEmpty()) {
                continue;
            }
            options.add(new ReportLanguage(
                    code,
                    code.toUpperCase(Locale.ROOT),
                    blankTo(language.nativeName(), code),
                    "rtl".equalsIgnoreCase(language.direction()) ? "rtl" : "ltr"));
        }
        return List.copyOf(options);
    }

    public String defaultLanguage() {
        String code = normalize(languages.defaultCode());
        return code.isEmpty() ? DEFAULT_LANGUAGE : code;
    }

    /** Normalized code when it is live, otherwise {@code null}. */
    public String resolve(String requested) {
        String code = normalize(requested);
        if (code.isEmpty()) {
            return null;
        }
        for (LanguageDto language : languages.findLive()) {
            if (code.equals(normalize(language.code()))) {
                return code;
            }
        }
        return null;
    }

    public ReportLanguage find(String code) {
        String normalized = normalize(code);
        for (ReportLanguage option : options()) {
            if (option.code().equals(normalized)) {
                return option;
            }
        }
        return null;
    }

    private static String normalize(String code) {
        return code == null ? "" : code.trim().toLowerCase(Locale.ROOT);
    }

    private static String blankTo(String value, String fallback) {
        return value == null || value.isBlank() ? fallback : value;
    }

    /**
     * One offered language. Getter-style accessors keep the Thymeleaf/SpEL
     * property names ({@code language.code}, {@code language.nativeName})
     * working without relying on record-component resolution support.
     */
    public record ReportLanguage(String code, String label, String nativeName, String direction) {

        public String getCode() {
            return code;
        }

        public String getLabel() {
            return label;
        }

        public String getNativeName() {
            return nativeName;
        }

        public String getDirection() {
            return direction;
        }

        public boolean isRtl() {
            return "rtl".equals(direction);
        }
    }
}
