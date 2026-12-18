package com.truereport.shared.retention;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;

/**
 * M6-09 retention configuration. {@code enabled} is the master switch
 * (default off, as before); {@code dryRun} reports per-class counts without
 * deleting anything; {@code days} overrides one data class at a time
 * (0 disables it, absent falls back to the {@code data_retention_policy}
 * row). Keys are normalised to kebab-case so both
 * {@code TRUEREPORT_RETENTION_DAYS_PUBLIC_SHARE_LINKS} and
 * {@code truereport.retention.days.public-share-links} address the same class.
 */
@ConfigurationProperties(prefix = "truereport.retention")
public record RetentionProperties(boolean enabled, boolean dryRun, String cron,
                                  Map<String, Integer> days) {

    public static final String DEFAULT_CRON = "0 30 2 * * *";

    public RetentionProperties {
        cron = cron == null || cron.isBlank() ? DEFAULT_CRON : cron;
        Map<String, Integer> normalized = new LinkedHashMap<>();
        if (days != null) {
            days.forEach((key, value) -> {
                if (value == null) {
                    return;
                }
                if (value < 0) {
                    throw new IllegalArgumentException(
                            "Retention days must be zero or positive for " + key);
                }
                normalized.put(normalize(key), value);
            });
        }
        days = Map.copyOf(normalized);
    }

    static String normalize(String key) {
        return key == null ? "" : key.trim().toLowerCase(Locale.ROOT).replace('_', '-');
    }

    /** Configured override for a data class, or -1 when the policy table decides. */
    public int overrideDays(String dataClass) {
        return days.getOrDefault(normalize(dataClass), -1);
    }
}
