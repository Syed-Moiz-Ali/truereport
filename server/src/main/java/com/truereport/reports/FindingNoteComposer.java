package com.truereport.reports;

import com.truereport.shared.taxonomy.FieldRole;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Pure composer for the customer-facing finding report line built from
 * structured technician selections. No Spring or DB dependencies.
 *
 * <p>C4-01: fields are ordered and labelled by their {@link FieldRole}
 * metadata; a field without a stored role falls back to the legacy code
 * mapping ({@link FieldRole#resolve}) so existing content behaves exactly
 * as before.
 */
public final class FindingNoteComposer {

    private static final int MAX_LENGTH = 400;
    private static final String HEAD_SEP = " \u2014 ";
    private static final String TAIL_SEP = ". ";

    private static final Set<String> REPORTABLE_RESULTS = Set.of(
            "ATTENTION_RECOMMENDED",
            "DEFECT_FOUND"
    );

    private static final List<FieldRole> HEAD_ORDER = List.of(
            FieldRole.LOCATION,
            FieldRole.COMPONENT,
            FieldRole.ISSUE_TYPE
    );

    private static final List<FieldRole> TAIL_FIXED_ORDER = List.of(
            FieldRole.CONDITION,
            FieldRole.CAUSE,
            FieldRole.CORRECTIVE,
            FieldRole.URGENCY
    );

    private static final List<FieldRole> DTC_ORDER = List.of(
            FieldRole.DTC_COUNT,
            FieldRole.DTC_CODE
    );

    private static final Set<FieldRole> EXCLUDED_ROLES = Set.of(
            FieldRole.SEVERITY,
            FieldRole.MEASUREMENT
    );

    private static final Map<FieldRole, String> STANDARD_LABEL_KEYS = Map.of(
            FieldRole.ISSUE_TYPE, "issueType",
            FieldRole.LOCATION, "location",
            FieldRole.COMPONENT, "component",
            FieldRole.CONDITION, "condition",
            FieldRole.CAUSE, "cause",
            FieldRole.CORRECTIVE, "action",
            FieldRole.URGENCY, "urgency",
            FieldRole.DTC_COUNT, "dtcCount",
            FieldRole.DTC_CODE, "dtcCode"
    );

    private FindingNoteComposer() {
    }

    public record NoteValue(
            String fieldCode,
            String fieldRole,
            String label,
            String valueIndex,
            String optionCode,
            String optionLabel,
            BigDecimal numericValue,
            String unitCode,
            String textValue,
            int sortOrder
    ) {
        public NoteValue(
                String fieldCode,
                String label,
                String valueIndex,
                String optionCode,
                String optionLabel,
                BigDecimal numericValue,
                String unitCode,
                String textValue,
                int sortOrder
        ) {
            this(fieldCode, null, label, valueIndex, optionCode, optionLabel,
                    numericValue, unitCode, textValue, sortOrder);
        }

        public NoteValue(
                String fieldCode,
                String label,
                String valueIndex,
                String optionCode,
                String optionLabel,
                BigDecimal numericValue,
                String unitCode,
                String textValue
        ) {
            this(fieldCode, label, valueIndex, optionCode, optionLabel,
                    numericValue, unitCode, textValue, 0);
        }

        /** C4-01 dual-read role: metadata first, legacy code mapping second. */
        public FieldRole role() {
            return FieldRole.resolve(fieldRole, fieldCode);
        }
    }

    public static String compose(String language, String resultCode, List<NoteValue> values) {
        if (resultCode == null || !REPORTABLE_RESULTS.contains(resultCode)
                || values == null || values.isEmpty()) {
            return "";
        }

        List<String> headParts = buildHead(values);
        List<String> tailSegments = buildTail(language, values);

        if (headParts.isEmpty() && tailSegments.isEmpty()) {
            return "";
        }

        String head = String.join(HEAD_SEP, headParts);
        if (tailSegments.isEmpty()) {
            return capAtBoundary(headParts, List.of(), head + ".");
        }
        String tail = String.join(TAIL_SEP, tailSegments) + ".";
        String full = head.isEmpty() ? tail : head + TAIL_SEP + tail;
        return capAtBoundary(headParts, tailSegments, full);
    }

    private static List<String> buildHead(List<NoteValue> values) {
        List<String> headParts = new ArrayList<>();
        Set<String> seenParts = new LinkedHashSet<>();

        for (FieldRole role : HEAD_ORDER) {
            LinkedHashSet<String> fieldTexts = new LinkedHashSet<>();
            for (NoteValue v : values) {
                if (role != v.role()) {
                    continue;
                }
                String text = nonBlank(v.optionLabel()) != null
                        ? v.optionLabel().trim()
                        : nonBlank(v.textValue());
                if (text == null) {
                    continue;
                }
                fieldTexts.add(text);
            }
            if (!fieldTexts.isEmpty()) {
                String joined = String.join(", ", fieldTexts);
                if (seenParts.add(joined)) {
                    headParts.add(joined);
                }
            }
        }
        return headParts;
    }

    private static List<String> buildTail(String language, List<NoteValue> values) {
        List<String> segments = new ArrayList<>();
        Set<String> seenSegments = new LinkedHashSet<>();

        for (FieldRole role : TAIL_FIXED_ORDER) {
            addTailRole(language, values, role, segments, seenSegments);
        }

        // Custom SELECT / TEXT fields (no role, or a role the note does not
        // render) ordered by sortOrder
        Map<String, List<NoteValue>> customGroups = new LinkedHashMap<>();
        List<NoteValue> sorted = values.stream()
                .filter(v -> v.fieldCode() != null && !isRenderedByRole(v.role()))
                .sorted(Comparator.comparingInt(NoteValue::sortOrder)
                        .thenComparing(NoteValue::fieldCode))
                .toList();
        for (NoteValue v : sorted) {
            customGroups.computeIfAbsent(v.fieldCode(), k -> new ArrayList<>()).add(v);
        }
        for (List<NoteValue> group : customGroups.values()) {
            addTailGroup(language, null, group, segments, seenSegments);
        }

        for (FieldRole role : DTC_ORDER) {
            addTailRole(language, values, role, segments, seenSegments);
        }
        return segments;
    }

    private static void addTailRole(
            String language,
            List<NoteValue> values,
            FieldRole role,
            List<String> segments,
            Set<String> seenSegments
    ) {
        List<NoteValue> matching = new ArrayList<>();
        for (NoteValue v : values) {
            if (role == v.role()) {
                matching.add(v);
            }
        }
        if (!matching.isEmpty()) {
            addTailGroup(language, role, matching, segments, seenSegments);
        }
    }

    /** Roles the note renders in a fixed position (or deliberately excludes). */
    private static boolean isRenderedByRole(FieldRole role) {
        return role != null
                && (HEAD_ORDER.contains(role)
                        || TAIL_FIXED_ORDER.contains(role)
                        || DTC_ORDER.contains(role)
                        || EXCLUDED_ROLES.contains(role));
    }

    private static void addTailGroup(
            String language,
            FieldRole role,
            List<NoteValue> group,
            List<String> segments,
            Set<String> seenSegments
    ) {
        String label = resolveLabel(language, role, group.get(0).label());
        if (label == null) {
            return;
        }
        LinkedHashSet<String> formattedValues = new LinkedHashSet<>();
        for (NoteValue v : group) {
            String formatted = formatTailValue(v);
            if (formatted != null) {
                formattedValues.add(formatted);
            }
        }
        if (formattedValues.isEmpty()) {
            return;
        }
        String segment = label + ": " + String.join(", ", formattedValues);
        if (seenSegments.add(segment)) {
            segments.add(segment);
        }
    }

    private static String resolveLabel(String language, FieldRole role, String customLabel) {
        String key = role == null ? null : STANDARD_LABEL_KEYS.get(role);
        if (key != null) {
            String bundleLabel = nonBlank(ReportMessages.label(language, key));
            if (bundleLabel != null) {
                return bundleLabel;
            }
        }
        return nonBlank(customLabel);
    }

    private static String formatTailValue(NoteValue v) {
        String opt = nonBlank(v.optionLabel());
        if (opt != null) {
            return opt;
        }
        String txt = nonBlank(v.textValue());
        if (txt != null) {
            return txt;
        }
        if (v.numericValue() != null) {
            String num = v.numericValue().stripTrailingZeros().toPlainString();
            String unit = nonBlank(v.unitCode());
            return unit != null ? num + " " + unit : num;
        }
        return null;
    }

    private static String capAtBoundary(
            List<String> headParts,
            List<String> tailSegments,
            String full
    ) {
        if (full.length() <= MAX_LENGTH) {
            return full;
        }
        String head = String.join(HEAD_SEP, headParts);
        List<String> trimmedTail = new ArrayList<>(tailSegments);
        while (!trimmedTail.isEmpty()) {
            trimmedTail.remove(trimmedTail.size() - 1);
            String candidate = trimmedTail.isEmpty()
                    ? (head.isEmpty() ? "" : head + ".")
                    : (head.isEmpty()
                            ? String.join(TAIL_SEP, trimmedTail) + "."
                            : head + TAIL_SEP + String.join(TAIL_SEP, trimmedTail) + ".");
            if (candidate.length() <= MAX_LENGTH) {
                return candidate;
            }
        }
        List<String> trimmedHead = new ArrayList<>(headParts);
        while (trimmedHead.size() > 1) {
            trimmedHead.remove(trimmedHead.size() - 1);
            String candidate = String.join(HEAD_SEP, trimmedHead) + ".";
            if (candidate.length() <= MAX_LENGTH) {
                return candidate;
            }
        }
        if (full.length() > MAX_LENGTH) {
            return full.substring(0, MAX_LENGTH - 1).trim() + ".";
        }
        return full;
    }

    private static String nonBlank(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
