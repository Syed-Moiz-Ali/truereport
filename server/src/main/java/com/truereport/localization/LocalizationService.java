package com.truereport.localization;

import com.truereport.localization.api.LanguageDtos.CoverageNamespace;
import com.truereport.localization.api.LanguageDtos.LanguageDto;
import com.truereport.localization.api.LanguageDtos.MeLanguageDto;
import com.truereport.localization.api.LanguageDtos.TranslationCoverageDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.i18n.LanguageCatalog;
import com.truereport.tenancy.OrganisationLanguageService;
import com.truereport.tenancy.OrganisationLanguageService.OrgLanguageConfig;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

/**
 * Content-language registry reads plus per-user language preference.
 *
 * <p>The registry is the {@code platform_languages} table (L5-01: the static
 * UI-message manifest and its lifecycle endpoints were removed; the table is
 * now only the content-language list, seeded by migrations).</p>
 */
@Service
public class LocalizationService {

    private final LanguageRepository languages;
    private final TranslationBacklogService backlog;
    private final LanguageCatalog languageCatalog;
    private final OrganisationLanguageService organisationLanguages;

    public LocalizationService(LanguageRepository languages, TranslationBacklogService backlog,
                               LanguageCatalog languageCatalog,
                               OrganisationLanguageService organisationLanguages) {
        this.languages = languages;
        this.backlog = backlog;
        this.languageCatalog = languageCatalog;
        this.organisationLanguages = organisationLanguages;
    }

    @Transactional(readOnly = true)
    public List<LanguageDto> activeLanguages() {
        // Every live registry row is user-selectable.
        return languages.findLive();
    }

    /** Platform-admin/no-organisation view of {@link #me(String, UUID)}. */
    @Transactional(readOnly = true)
    public MeLanguageDto me(String userId) {
        return me(userId, null);
    }

    /**
     * L4-01: the stored preference resolved against the organisation subset
     * (platform-supported ⊇ tenant-enabled → org default → user pref). The
     * response carries the allowed list and default so app pickers can filter;
     * the original language/direction/fallback fields keep their meaning.
     */
    @Transactional(readOnly = true)
    public MeLanguageDto me(String userId, UUID organisationId) {
        String fallback = canonicalCode();
        OrgLanguageConfig scope = organisationLanguages.config(organisationId);
        String stored = languages.preferredLanguage(userId).orElse(null);
        String resolved = organisationLanguages.resolveForUser(stored, organisationId);
        LanguageDto selected = languages.find(resolved)
                .filter(LocalizationService::isActive)
                .orElseGet(() -> languages.find(fallback)
                        .filter(LocalizationService::isActive)
                        .orElse(null));
        String language = selected == null ? fallback : selected.code();
        String direction = selected == null ? "ltr" : selected.direction();
        return new MeLanguageDto(language, direction, fallback,
                scope.allowedLanguages(), scope.defaultLanguage());
    }

    @Transactional
    public MeLanguageDto setMyLanguage(String userId, String code) {
        return setMyLanguage(userId, code, null);
    }

    /**
     * L4-01: persists the preference clamped to the organisation subset. A
     * code outside the subset stores the organisation default instead of
     * failing, so a tenant config change never locks a user out.
     */
    @Transactional
    public MeLanguageDto setMyLanguage(String userId, String code, UUID organisationId) {
        if (code == null || code.isBlank()) {
            throw validation("language", "LANGUAGE_REQUIRED", "error.validation.failed");
        }
        String target = normalize(code);
        LanguageDto language = languages.find(target)
                .filter(LocalizationService::isActive)
                .orElseThrow(() -> validation("language", "LANGUAGE_INACTIVE",
                        "error.locale.invalid"));
        String resolved = organisationLanguages.resolveForUser(language.code(), organisationId);
        LanguageDto effective = resolved.equals(language.code())
                ? language
                : languages.find(resolved).filter(LocalizationService::isActive).orElse(language);
        languages.savePreference(userId, effective.code());
        OrgLanguageConfig scope = organisationLanguages.config(organisationId);
        return new MeLanguageDto(effective.code(), effective.direction(), canonicalCode(),
                scope.allowedLanguages(), scope.defaultLanguage());
    }

    @Transactional(readOnly = true)
    public TranslationCoverageDto coverage() {
        List<String> codes = languages.findLive().stream().map(LanguageDto::code).toList();
        List<LanguageDto> targets = languages.findLive().stream()
                .filter(language -> !language.isDefault())
                .toList();
        Map<String, Integer> totals = new LinkedHashMap<>();
        Map<String, List<String>> missing = new LinkedHashMap<>();
        String[] namespaces = {"master.categories", "master.items", "master.options",
                "master.templates", "master.documentTypes"};
        String[] entityTypes = {"CATEGORY", "ITEM", "OPTION_VALUE", "TEMPLATE", "DOCUMENT_TYPE"};
        for (int i = 0; i < namespaces.length; i++) {
            totals.put(namespaces[i], 0);
            missing.put(namespaces[i], new ArrayList<>());
        }
        for (LanguageDto language : targets) {
            var backlogForLanguage = backlog.backlog(language.code());
            for (var group : backlogForLanguage.groups()) {
                int index = java.util.Arrays.asList(entityTypes).indexOf(group.entityType());
                if (index < 0) {
                    continue;
                }
                String namespace = namespaces[index];
                totals.merge(namespace, group.total(), Integer::sum);
                for (var item : group.items()) {
                    if (!"APPROVED".equals(item.status())) {
                        missing.get(namespace).add(language.code() + ":" + item.entityCode());
                    }
                }
            }
        }
        Map<String, CoverageNamespace> result = new LinkedHashMap<>();
        for (String namespace : namespaces) {
            result.put(namespace, new CoverageNamespace(
                    totals.getOrDefault(namespace, 0),
                    missing.getOrDefault(namespace, List.of())));
        }
        return new TranslationCoverageDto(codes, result);
    }

    private String canonicalCode() {
        String stored = languages.defaultCode();
        if (stored != null && !stored.isBlank()) {
            return normalize(stored);
        }
        return normalize(languageCatalog.defaultLanguage());
    }

    private static boolean isActive(LanguageDto language) {
        return language.active() && "LIVE".equals(language.status());
    }

    private static String normalize(String code) {
        return code == null ? "" : code.trim().toLowerCase(Locale.ROOT);
    }

    private static ApiException validation(String field, String code, String messageKey) {
        return ApiException.validation(code, "Invalid language request",
                List.of(FieldIssue.of(field, code, messageKey)));
    }
}
