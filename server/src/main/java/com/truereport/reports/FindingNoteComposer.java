package com.truereport.reports;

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
 */
public final class FindingNoteComposer {

    private static final int MAX_LENGTH = 400;
    private static final String HEAD_SEP = " \u2014 ";
    private static final String TAIL_SEP = ". ";

    private static final Set<String> REPORTABLE_RESULTS = Set.of(
            "ATTENTION_RECOMMENDED",
            "DEFECT_FOUND"
    );

    private static final List<String> HEAD_ORDER = List.of(
            "LOCATION",
            "COMPONENT",
            "ISSUE_TYPE"
    );

    private static final List<String> TAIL_FIXED_ORDER = List.of(
            "CONDITION",
            "CAUSE",
            "ACTION",
            "URGENCY"
    );

    private static final List<String> DTC_ORDER = List.of(
            "DTC_COUNT",
            "DTC_CODE"
    );

    private static final Set<String> EXCLUDED_FIELDS = Set.of(
            "SEVERITY",
            "MEASUREMENT"
    );

    private static final Map<String, String> STANDARD_LABEL_KEYS = Map.of(
            "ISSUE_TYPE", "issueType",
            "LOCATION", "location",
            "COMPONENT", "component",
            "CONDITION", "condition",
            "CAUSE", "cause",
            "ACTION", "action",
            "URGENCY", "urgency",
            "DTC_COUNT", "dtcCount",
            "DTC_CODE", "dtcCode"
    );

    private FindingNoteComposer() {
    }

    public record NoteValue(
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

        for (String code : HEAD_ORDER) {
            LinkedHashSet<String> fieldTexts = new LinkedHashSet<>();
            for (NoteValue v : values) {
                if (!code.equals(v.fieldCode())) {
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

        for (String code : TAIL_FIXED_ORDER) {
            addTailField(language, values, code, segments, seenSegments);
        }

        // Custom SELECT / TEXT fields ordered by sortOrder
        Map<String, List<NoteValue>> customGroups = new LinkedHashMap<>();
        List<NoteValue> sorted = values.stream()
                .filter(v -> v.fieldCode() != null && !isKnownNonCustom(v.fieldCode()))
                .sorted(Comparator.comparingInt(NoteValue::sortOrder)
                        .thenComparing(NoteValue::fieldCode))
                .toList();
        for (NoteValue v : sorted) {
            customGroups.computeIfAbsent(v.fieldCode(), k -> new ArrayList<>()).add(v);
        }
        for (List<NoteValue> group : customGroups.values()) {
            addTailGroup(language, group.get(0).fieldCode(), group, segments, seenSegments);
        }

        for (String code : DTC_ORDER) {
            addTailField(language, values, code, segments, seenSegments);
        }
        return segments;
    }

    private static boolean isKnownNonCustom(String code) {
        return HEAD_ORDER.contains(code)
                || TAIL_FIXED_ORDER.contains(code)
                || DTC_ORDER.contains(code)
                || EXCLUDED_FIELDS.contains(code);
    }

    private static void addTailField(
            String language,
            List<NoteValue> values,
            String fieldCode,
            List<String> segments,
            Set<String> seenSegments
    ) {
        List<NoteValue> matching = new ArrayList<>();
        for (NoteValue v : values) {
            if (fieldCode.equals(v.fieldCode())) {
                matching.add(v);
            }
        }
        if (!matching.isEmpty()) {
            addTailGroup(language, fieldCode, matching, segments, seenSegments);
        }
    }

    private static void addTailGroup(
            String language,
            String fieldCode,
            List<NoteValue> group,
            List<String> segments,
            Set<String> seenSegments
    ) {
        String label = resolveLabel(language, fieldCode, group.get(0).label());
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

    private static String resolveLabel(String language, String fieldCode, String customLabel) {
        String key = STANDARD_LABEL_KEYS.get(fieldCode);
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
