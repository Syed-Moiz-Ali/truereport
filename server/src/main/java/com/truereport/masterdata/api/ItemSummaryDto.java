package com.truereport.masterdata.api;

import java.util.Map;
import java.util.UUID;

public record ItemSummaryDto(
        UUID id,
        String stableCode,
        UUID categoryId,
        String categoryLabelEn,
        String categoryLabelAr,
        String status,
        Integer currentVersion,
        String label,
        String instruction,
        boolean sampleData,
        String updatedAt,
        String measurementUnit,
        String sensorTool,
        String standardSpec,
        boolean safetyCritical,
        boolean multiPoint,
        Integer maxTyreAgeYears,
        boolean allowFreeTextNote,
        int sortOrder,
        String guideImageId,
        Map<String, Map<String, String>> translations,
        String labelEn,
        String labelAr,
        String standardSpecEn,
        String standardSpecAr,
        String translationStatus,
        String organisationId
) {
    /** Pre-C6-01 shape: platform-global content, no owning organisation. */
    public ItemSummaryDto(UUID id, String stableCode, UUID categoryId,
                          String categoryLabelEn, String categoryLabelAr, String status,
                          Integer currentVersion, String label, String instruction,
                          boolean sampleData, String updatedAt, String measurementUnit,
                          String sensorTool, String standardSpec, boolean safetyCritical,
                          boolean multiPoint, Integer maxTyreAgeYears, boolean allowFreeTextNote,
                          int sortOrder, String guideImageId,
                          Map<String, Map<String, String>> translations,
                          String labelEn, String labelAr, String standardSpecEn,
                          String standardSpecAr, String translationStatus) {
        this(id, stableCode, categoryId, categoryLabelEn, categoryLabelAr, status,
                currentVersion, label, instruction, sampleData, updatedAt, measurementUnit,
                sensorTool, standardSpec, safetyCritical, multiPoint, maxTyreAgeYears,
                allowFreeTextNote, sortOrder, guideImageId, translations, labelEn, labelAr,
                standardSpecEn, standardSpecAr, translationStatus, null);
    }
}
