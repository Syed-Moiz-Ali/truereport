package com.truereport.identity.api;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.MissingResourceException;
import java.util.ResourceBundle;

/**
 * Reset-page labels (M0-08), mirroring {@code ReportMessages}: wording
 * lives in {@code i18n/reset_{en,ar,es,fr}.properties}, per-key fallback
 * to English. No literal user-facing text may be added here.
 */
public final class PasswordResetMessages {

    private static final String BASE_NAME = "i18n.reset";

    public static final List<String> LABEL_KEYS = List.of(
            "title", "heading", "instructions", "newPassword", "confirmPassword",
            "submit", "policyHint", "mismatch", "required",
            "invalidTitle", "invalidBody", "usedTitle", "usedBody",
            "policyError", "rateLimited", "successTitle", "successBody", "networkError");

    private PasswordResetMessages() {
    }

    public static Map<String, Object> labels(String language) {
        Map<String, Object> labels = new LinkedHashMap<>();
        for (String key : LABEL_KEYS) {
            labels.put(key, value(language, key));
        }
        return labels;
    }

    private static String value(String language, String key) {
        ResourceBundle target = target(language);
        if (target.containsKey(key)) {
            return target.getString(key);
        }
        return english().getString(key);
    }

    private static ResourceBundle target(String language) {
        if (language == null || language.isBlank()) {
            return english();
        }
        Locale locale = Locale.forLanguageTag(language.trim().toLowerCase(Locale.ROOT));
        if (Locale.ENGLISH.equals(locale)) {
            return english();
        }
        try {
            return ResourceBundle.getBundle(BASE_NAME, locale);
        } catch (MissingResourceException exception) {
            return english();
        }
    }

    private static ResourceBundle english() {
        return ResourceBundle.getBundle(BASE_NAME, Locale.ENGLISH);
    }
}
