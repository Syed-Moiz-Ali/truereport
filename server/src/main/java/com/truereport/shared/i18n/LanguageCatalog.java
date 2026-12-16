package com.truereport.shared.i18n;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;

/**
 * Supported content languages, read once from the {@code platform_languages}
 * registry (L5-01: the JSON manifest was removed; the database is the single
 * source of truth for content languages).
 *
 * <p>The registry table is seeded by migrations and edited only by operations
 * SQL, so the set is loaded lazily on first use and then served from memory.
 * The runtime set is thread-safe: request threads may read it concurrently.</p>
 */
@Component
public class LanguageCatalog {

    private final JdbcTemplate jdbc;
    private final String configuredDefault;
    private final List<String> languages = new CopyOnWriteArrayList<>();
    private final Set<String> supported = ConcurrentHashMap.newKeySet();
    private final Object loadLock = new Object();
    private volatile String defaultLanguage = "en";
    private volatile boolean loaded;

    public LanguageCatalog(JdbcTemplate jdbc,
                           @Value("${truereport.i18n.default-language:}") String configuredDefault) {
        this.jdbc = jdbc;
        this.configuredDefault = normalize(configuredDefault);
    }

    private void ensureLoaded() {
        if (loaded) {
            return;
        }
        synchronized (loadLock) {
            if (loaded) {
                return;
            }
            List<String> codes = jdbc.queryForList("""
                    SELECT code FROM platform_languages
                    WHERE active = TRUE AND status = 'LIVE'
                    ORDER BY sort_order, code
                    """, String.class);
            for (String code : codes) {
                String normalized = normalize(code);
                if (!normalized.isBlank() && supported.add(normalized)) {
                    languages.add(normalized);
                }
            }
            String storedDefault = jdbc.query("""
                    SELECT code FROM platform_languages WHERE is_default = TRUE
                    """, rs -> rs.next() ? rs.getString(1) : null);
            String normalizedDefault = normalize(storedDefault);
            if (!normalizedDefault.isBlank()) {
                defaultLanguage = normalizedDefault;
            } else if (!configuredDefault.isBlank()) {
                defaultLanguage = configuredDefault;
            }
            loaded = true;
        }
    }

    public String defaultLanguage() {
        ensureLoaded();
        return defaultLanguage;
    }

    public List<String> languages() {
        ensureLoaded();
        return List.copyOf(languages);
    }

    public boolean isSupported(String code) {
        ensureLoaded();
        return code != null && supported.contains(normalize(code));
    }

    public String normalize(String code) {
        return code == null ? "" : code.trim().toLowerCase(Locale.ROOT);
    }

    /**
     * Resolves the first supported language from an {@code Accept-Language}
     * header, honouring q-values and falling back from {@code es-MX} to
     * {@code es}. Returns {@code null} when none of the requested languages is
     * supported so callers can try the user's saved preference next.
     */
    public String firstSupported(String header) {
        if (header == null || header.isBlank()) {
            return null;
        }
        List<Locale.LanguageRange> ranges;
        try {
            ranges = Locale.LanguageRange.parse(header);
        } catch (IllegalArgumentException exception) {
            return null;
        }
        ensureLoaded();
        for (Locale.LanguageRange range : ranges) {
            String candidate = normalize(range.getRange());
            if (candidate.isBlank()) {
                continue;
            }
            if (supported.contains(candidate)) {
                return candidate;
            }
            int separator = candidate.indexOf('-');
            if (separator > 0) {
                String base = candidate.substring(0, separator);
                if (supported.contains(base)) {
                    return base;
                }
            }
        }
        return null;
    }

    public String fromAcceptLanguage(String header) {
        String supported = firstSupported(header);
        return supported == null ? defaultLanguage() : supported;
    }
}
