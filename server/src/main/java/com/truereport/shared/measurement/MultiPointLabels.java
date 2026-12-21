package com.truereport.shared.measurement;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;

/**
 * REC-05 (MPI-01): the ordered measurement-point labels of a multi-point item.
 *
 * <p>The list is configuration (platform item version payload), never code:
 * the technician sheet renders exactly the labels the pin serves. A version
 * without an explicit list keeps the historical default so old drafts, old
 * snapshots and unconfigured items behave exactly as before.</p>
 */
public final class MultiPointLabels {

    /** The historical hardcoded list, now only the fallback. */
    public static final List<String> DEFAULT = List.of("FL", "FR", "RL", "RR");

    public static final int MIN = 2;
    public static final int MAX = 12;
    public static final int MAX_LENGTH = 40;

    private static final ObjectMapper JSON = new ObjectMapper();

    private MultiPointLabels() {
    }

    /** Configured labels, or the default when absent (legacy pin / unset draft). */
    public static List<String> resolve(List<String> configured) {
        if (configured == null || configured.isEmpty()) {
            return DEFAULT;
        }
        return List.copyOf(configured);
    }

    /**
     * Trimmed labels in order. Rejects a count outside {@code MIN..MAX}, blanks,
     * labels longer than {@code MAX_LENGTH} and duplicates that differ only by
     * case. The thrown message names the violated rule (MULTI_POINT_LABELS_*).
     */
    public static List<String> normalize(List<String> labels) {
        if (labels == null || labels.size() < MIN || labels.size() > MAX) {
            throw new IllegalArgumentException("MULTI_POINT_LABELS_COUNT");
        }
        List<String> normalized = new ArrayList<>(labels.size());
        LinkedHashSet<String> seen = new LinkedHashSet<>();
        for (String raw : labels) {
            String label = raw == null ? "" : raw.trim();
            if (label.isEmpty()) {
                throw new IllegalArgumentException("MULTI_POINT_LABELS_BLANK");
            }
            if (label.length() > MAX_LENGTH) {
                throw new IllegalArgumentException("MULTI_POINT_LABELS_LENGTH");
            }
            if (!seen.add(label.toLowerCase(Locale.ROOT))) {
                throw new IllegalArgumentException("MULTI_POINT_LABELS_DUPLICATE");
            }
            normalized.add(label);
        }
        return List.copyOf(normalized);
    }

    public static boolean isValid(List<String> labels) {
        try {
            normalize(labels);
            return true;
        } catch (IllegalArgumentException invalid) {
            return false;
        }
    }

    /** Stored payload. Null and empty both serialize as an empty array. */
    public static String toJson(List<String> labels) {
        try {
            return JSON.writeValueAsString(labels == null ? List.of() : labels);
        } catch (Exception error) {
            throw new IllegalStateException("Unable to serialize measurement points", error);
        }
    }

    /** Stored payload back to a list; null, blank or invalid JSON is empty. */
    public static List<String> fromJson(String json) {
        if (json == null || json.isBlank()) {
            return List.of();
        }
        try {
            List<String> parsed = JSON.readValue(json, new TypeReference<List<String>>() {
            });
            return parsed == null ? List.of() : parsed;
        } catch (Exception invalid) {
            return List.of();
        }
    }
}
