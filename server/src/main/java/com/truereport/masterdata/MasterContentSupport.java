package com.truereport.masterdata;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * ARCH-01: small helpers shared by the master-content collaborators, moved
 * verbatim out of {@link MasterContentService}. A plain static utility - not
 * a bean.
 */
final class MasterContentSupport {

    private MasterContentSupport() {
    }

    static Map<String, Map<String, String>> providedTranslations(
            Map<String, Map<String, String>> provided) {
        return provided == null ? Map.of() : provided;
    }

    static String firstNonBlank(String preferred, String fallback) {
        if (preferred != null && !preferred.isBlank()) {
            return preferred.trim();
        }
        return fallback == null ? "" : fallback.trim();
    }

    static boolean notBlank(String value) {
        return value != null && !value.isBlank();
    }

    static Map<String, String> fieldMap(String... pairs) {
        Map<String, String> fields = new LinkedHashMap<>();
        for (int index = 0; index + 1 < pairs.length; index += 2) {
            String value = pairs[index + 1];
            if (value != null && !value.isBlank()) {
                fields.put(pairs[index], value);
            }
        }
        return fields;
    }

    /**
     * Preserved verbatim from {@code MasterContentService}: it was already
     * unreachable there (the live validator is
     * {@code ConfigValidators.requireBilingual}). Kept so the ARCH-01 split
     * moves code without deleting any.
     */
    static void requireBilingual(String field, String en, String ar) {
        List<FieldIssue> issues = new ArrayList<>();
        if (!notBlank(en)) {
            issues.add(FieldIssue.of(
                    field + "En", "TRANSLATION_REQUIRED", "error.translation.required"));
        }
        if (!issues.isEmpty()) {
            throw ApiException.validation("TRANSLATION_REQUIRED",
                    "An English value is required", issues);
        }
    }
}
