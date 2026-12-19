package com.truereport.masterdata.config;

import com.truereport.masterdata.config.PlatformMasterDtos.IssueFieldDto;
import com.truereport.masterdata.config.PlatformMasterDtos.MeasurementBandDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.taxonomy.FieldRole;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

public final class ConfigValidators {

    public static final Set<String> RESULT_CODES = Set.of(
            "NO_ISSUE_OBSERVED", "ATTENTION_RECOMMENDED", "DEFECT_FOUND",
            "NOT_CHECKED", "NOT_APPLICABLE", "COULD_NOT_VERIFY");
    public static final Set<String> INPUT_TYPES = Set.of("SELECT", "MULTI_SELECT", "NUMBER", "BOOLEAN", "TEXT");
    public static final Set<String> EVIDENCE_TYPES = Set.of("PHOTO", "VIDEO", "DOCUMENT");
    public static final Set<String> DIRECTIONS = Set.of("HIGHER_IS_BETTER", "LOWER_IS_BETTER");

    private ConfigValidators() {
    }

    public static void validateMeasurementBands(List<MeasurementBandDto> bands) {
        if (bands == null || bands.isEmpty()) {
            return;
        }
        List<FieldIssue> issues = new ArrayList<>();
        for (MeasurementBandDto band : bands) {
            if (!RESULT_CODES.contains(band.resultCode())) {
                issues.add(FieldIssue.of("resultCode", "RESULT_CODE_INVALID", "error.resultOption.invalid"));
            }
            if (!DIRECTIONS.contains(band.direction())) {
                issues.add(FieldIssue.of("direction", "DIRECTION_INVALID", "error.measurementBands.invalid"));
            }
            if (band.minValue() == null || band.maxValue() == null
                    || band.minValue().compareTo(band.maxValue()) >= 0) {
                issues.add(FieldIssue.of("bands", "MEASUREMENT_RANGE", "error.measurementBands.invalid"));
            }
        }
        bands.stream()
                .collect(java.util.stream.Collectors.groupingBy(
                        b -> b.fieldCode() + "|" + b.unitCode() + "|" + b.direction()))
                .forEach((key, group) -> {
                    List<MeasurementBandDto> sorted = new ArrayList<>(group);
                    sorted.sort(Comparator.comparing(MeasurementBandDto::minValue));
                    for (int i = 1; i < sorted.size(); i++) {
                        MeasurementBandDto previous = sorted.get(i - 1);
                        MeasurementBandDto current = sorted.get(i);
                        if (previous.maxValue().compareTo(current.minValue()) > 0) {
                            issues.add(FieldIssue.of("bands", "MEASUREMENT_OVERLAP",
                                    "error.measurementBands.invalid"));
                        }
                    }
                });
        if (!issues.isEmpty()) {
            throw ApiException.validation("MEASUREMENT_BANDS_INVALID",
                    "Measurement bands must be contiguous and non-overlapping", issues);
        }
    }

    public static void validateIssueFields(List<IssueFieldDto> fields, Set<String> optionSetCodes,
                                           Map<String, String> fieldScopeBySetCode,
                                           Map<String, String> tenantOwnerBySetCode) {
        if (fields == null || fields.isEmpty()) {
            return;
        }
        List<FieldIssue> issues = new ArrayList<>();
        Set<String> codes = new HashSet<>();
        for (IssueFieldDto field : fields) {
            if (field.fieldCode() == null || field.fieldCode().isBlank()) {
                issues.add(FieldIssue.of("fieldCode", "FIELD_CODE_REQUIRED", "error.issueFields.invalid"));
                continue;
            }
            if (!codes.add(field.fieldCode())) {
                issues.add(FieldIssue.of(field.fieldCode(), "FIELD_CODE_DUPLICATE", "error.issueFields.invalid"));
            }
            if (!INPUT_TYPES.contains(field.inputType())) {
                issues.add(FieldIssue.of(field.fieldCode() + ".inputType", "INPUT_TYPE_INVALID",
                        "error.issueFields.invalid"));
            }
            if (field.fieldRole() != null && !field.fieldRole().isBlank()
                    && FieldRole.parse(field.fieldRole()) == null) {
                issues.add(FieldIssue.of(field.fieldCode() + ".fieldRole", "FIELD_ROLE_INVALID",
                        "error.issueFields.invalid"));
            }
            boolean needsOptions = "SELECT".equals(field.inputType()) || "MULTI_SELECT".equals(field.inputType());
            if (needsOptions && (field.optionSetCode() == null || field.optionSetCode().isBlank())) {
                issues.add(FieldIssue.of(field.fieldCode() + ".optionSetCode", "OPTION_SET_REQUIRED",
                        "error.issueFields.invalid"));
            }
            if (field.optionSetCode() != null && !field.optionSetCode().isBlank()
                    && !optionSetCodes.contains(field.optionSetCode())) {
                issues.add(FieldIssue.of(field.fieldCode() + ".optionSetCode", "OPTION_SET_UNKNOWN",
                        "error.issueFields.invalid"));
            }
            // O3-02: a field-specific set (domain_key = FIELD:{id}) may only be
            // referenced by the field it belongs to - never across fields, and
            // never from a field that has no id yet.
            String scopedFieldId = field.optionSetCode() == null
                    ? null : fieldScopeBySetCode.get(field.optionSetCode());
            if (scopedFieldId != null && (field.id() == null || field.id().isBlank()
                    || !field.id().equals(scopedFieldId))) {
                issues.add(FieldIssue.of(field.fieldCode() + ".optionSetCode",
                        "OPTION_SET_FIELD_MISMATCH", "error.issueFields.invalid"));
            }
            // O6-01 (O5-01 follow-up): issue fields are platform master data, so a
            // tenant-owned set must never be linked to one - every tenant reads
            // platform items, which would expose that tenant's values. Neither
            // the option set nor the unit set may be tenant-owned here.
            if (field.optionSetCode() != null
                    && tenantOwnerBySetCode.containsKey(field.optionSetCode())) {
                issues.add(FieldIssue.of(field.fieldCode() + ".optionSetCode",
                        "OPTION_SET_TENANT_OWNED", "error.issueFields.invalid"));
            }
            if (field.unitSetCode() != null
                    && tenantOwnerBySetCode.containsKey(field.unitSetCode())) {
                issues.add(FieldIssue.of(field.fieldCode() + ".unitSetCode",
                        "OPTION_SET_TENANT_OWNED", "error.issueFields.invalid"));
            }
            if (field.requiredForStatuses() != null) {
                for (String status : field.requiredForStatuses()) {
                    if (!RESULT_CODES.contains(status)) {
                        issues.add(FieldIssue.of(field.fieldCode() + ".requiredForStatuses",
                                "RESULT_CODE_INVALID", "error.resultOption.invalid"));
                    }
                }
            }
            if ("NUMBER".equals(field.inputType()) && field.minValue() != null && field.maxValue() != null
                    && field.minValue().compareTo(field.maxValue()) >= 0) {
                issues.add(FieldIssue.of(field.fieldCode() + ".range", "NUMBER_RANGE",
                        "error.issueFields.invalid"));
            }
        }
        fields.stream()
                .filter(f -> f.dependsOnFieldCode() != null && !f.dependsOnFieldCode().isBlank())
                .forEach(f -> {
                    if (!codes.contains(f.dependsOnFieldCode())) {
                        issues.add(FieldIssue.of(f.fieldCode() + ".dependsOnFieldCode",
                                "DEPENDENCY_UNKNOWN", "error.issueFields.invalid"));
                    }
                });
        if (!issues.isEmpty()) {
            throw ApiException.validation("ISSUE_FIELDS_INVALID",
                    "Issue field configuration is invalid", issues);
        }
    }

    public static void requireBilingual(String field, String en, String ar, List<FieldIssue> issues) {
        if (en == null || en.isBlank()) {
            issues.add(FieldIssue.of(field + "En", "TRANSLATION_REQUIRED", "error.translation.required"));
        }
        if (ar == null || ar.isBlank()) {
            issues.add(FieldIssue.of(field + "Ar", "TRANSLATION_REQUIRED", "error.translation.required"));
        }
    }

    public static boolean blank(BigDecimal value) {
        return value == null;
    }
}
