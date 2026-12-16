package com.truereport.tenancy;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.i18n.LanguageCatalog;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

/**
 * L4-01: resolves the UI-language scope of one organisation.
 *
 * <p>Resolution order (localization §9): platform-supported ⊇ tenant-enabled
 * ⊆ platform → organisation default → user preference. Tenant config is a
 * subset plus a default only: organisations never create languages.
 * {@code organisations.enabled_languages} is a CSV, NULL/empty means every
 * platform language (V168 rollback = ignore both columns). Unknown or retired
 * codes are ignored with a warning and an empty intersection falls back to the
 * platform list, so a stale tenant row can never lock a user out.</p>
 */
@Service
public class OrganisationLanguageService {

    private static final Logger log = LoggerFactory.getLogger(OrganisationLanguageService.class);
    private static final String CSV_SEPARATOR = ",";
    private static final String ENGLISH = "en";

    private final OrganisationRepository organisations;
    private final LanguageCatalog languageCatalog;

    public OrganisationLanguageService(OrganisationRepository organisations,
                                       LanguageCatalog languageCatalog) {
        this.organisations = organisations;
        this.languageCatalog = languageCatalog;
    }

    /** Effective scope: the enabled subset (never empty) and its default. */
    public record OrgLanguageConfig(List<String> allowedLanguages, String defaultLanguage) {
        public OrgLanguageConfig {
            allowedLanguages = allowedLanguages == null
                    ? List.of() : List.copyOf(allowedLanguages);
        }
    }

    @Transactional(readOnly = true)
    public OrgLanguageConfig config(UUID organisationId) {
        List<String> platform = platformLanguages();
        if (organisationId == null) {
            // Platform admins have no organisation: the whole platform list.
            return new OrgLanguageConfig(platform, defaultOf(platform, null));
        }
        Organisation organisation = organisations.findById(organisationId).orElse(null);
        if (organisation == null) {
            return new OrgLanguageConfig(platform, defaultOf(platform, null));
        }
        List<String> enabled = intersection(platform, organisation.getEnabledLanguages(),
                organisationId);
        if (enabled.isEmpty()) {
            enabled = platform;
        }
        return new OrgLanguageConfig(enabled,
                defaultOf(enabled, organisation.getDefaultLanguage()));
    }

    public List<String> allowedLanguages(UUID organisationId) {
        return config(organisationId).allowedLanguages();
    }

    public String defaultLanguage(UUID organisationId) {
        return config(organisationId).defaultLanguage();
    }

    /**
     * The stored user preference when the organisation allows it, else the
     * organisation default (never blank).
     */
    public String resolveForUser(String storedPreference, UUID organisationId) {
        OrgLanguageConfig config = config(organisationId);
        String preference = normalize(storedPreference);
        return config.allowedLanguages().contains(preference)
                ? preference : config.defaultLanguage();
    }

    /**
     * Validates an admin update and returns the stored shape: enabled codes
     * must be platform-supported, the default must be one of them. A null
     * argument means "keep the current value"; an empty enabled list clears the
     * subset (all languages enabled).
     */
    public OrgLanguageConfig validateForUpdate(Organisation organisation,
                                               List<String> requestedLanguages,
                                               String requestedDefault) {
        List<String> platform = platformLanguages();
        List<String> currentEnabled = intersection(platform,
                organisation.getEnabledLanguages(), organisation.getId());
        if (currentEnabled.isEmpty()) {
            currentEnabled = platform;
        }
        String currentDefault = defaultOf(currentEnabled, organisation.getDefaultLanguage());

        List<String> enabled = currentEnabled;
        if (requestedLanguages != null) {
            LinkedHashSet<String> requested = new LinkedHashSet<>();
            for (String raw : requestedLanguages) {
                String code = normalize(raw);
                if (!platform.contains(code)) {
                    throw validation("enabledLanguages", "LANGUAGE_INVALID",
                            "error.locale.invalid");
                }
                requested.add(code);
            }
            enabled = requested.isEmpty() ? platform : ordered(platform, requested);
        }

        String defaultLanguage = currentDefault;
        if (requestedDefault != null && !requestedDefault.isBlank()) {
            String code = normalize(requestedDefault);
            if (!platform.contains(code) || !enabled.contains(code)) {
                throw validation("defaultLanguage", "LANGUAGE_INVALID",
                        "error.locale.invalid");
            }
            defaultLanguage = code;
        }
        // The stored default must always be part of the stored subset.
        return new OrgLanguageConfig(enabled, defaultOf(enabled, defaultLanguage));
    }

    /** CSV for storage; null when every platform language is enabled. */
    public String toStoredCsv(List<String> enabled, List<String> platform) {
        if (enabled == null || enabled.isEmpty() || enabled.containsAll(platform)) {
            return null;
        }
        return String.join(CSV_SEPARATOR, enabled);
    }

    /** Platform-supported UI languages, English first, from the runtime catalog. */
    public List<String> platformLanguages() {
        LinkedHashSet<String> codes = new LinkedHashSet<>();
        for (String code : languageCatalog.languages()) {
            String normalized = normalize(code);
            if (!normalized.isEmpty()) {
                codes.add(normalized);
            }
        }
        if (codes.isEmpty()) {
            codes.add(ENGLISH);
        }
        List<String> ordered = new ArrayList<>(codes);
        if (ordered.remove(ENGLISH)) {
            ordered.add(0, ENGLISH);
        }
        return List.copyOf(ordered);
    }

    private List<String> intersection(List<String> platform, String csv, UUID organisationId) {
        if (csv == null || csv.isBlank()) {
            return List.of();
        }
        LinkedHashSet<String> requested = new LinkedHashSet<>();
        for (String raw : csv.split(CSV_SEPARATOR)) {
            String code = normalize(raw);
            if (!code.isEmpty()) {
                requested.add(code);
            }
        }
        List<String> allowed = ordered(platform, requested);
        for (String code : requested) {
            if (!platform.contains(code)) {
                log.warn("Ignoring unknown language '{}' in organisation {} language config",
                        code, organisationId);
            }
        }
        return allowed;
    }

    /** [requested] in platform order (English first), dropping unknown codes. */
    private static List<String> ordered(List<String> platform, LinkedHashSet<String> requested) {
        List<String> result = new ArrayList<>();
        for (String code : platform) {
            if (requested.contains(code)) {
                result.add(code);
            }
        }
        return List.copyOf(result);
    }

    private static String defaultOf(List<String> enabled, String configured) {
        String code = normalize(configured);
        if (!code.isEmpty() && enabled.contains(code)) {
            return code;
        }
        if (enabled.contains(ENGLISH)) {
            return ENGLISH;
        }
        return enabled.isEmpty() ? ENGLISH : enabled.getFirst();
    }

    private static String normalize(String code) {
        return code == null ? "" : code.trim().toLowerCase(Locale.ROOT);
    }

    private static ApiException validation(String field, String code, String messageKey) {
        return ApiException.validation(code, "Invalid language configuration",
                List.of(FieldIssue.of(field, code, messageKey)));
    }
}
