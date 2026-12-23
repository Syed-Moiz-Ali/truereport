package com.truereport.masterdata.config;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

public final class PlatformMasterDtos {

    private PlatformMasterDtos() {
    }

    public record ReorderIdsRequest(List<String> orderedIds) {
    }

    public record ReorderCodesRequest(List<String> orderedCodes) {
    }

    public record ItemMetadataDto(
            String itemId,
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
            String standardSpecEn,
            String standardSpecAr,
            /** REC-05: ordered measurement-point labels; empty = served default. */
            List<String> multiPointLabels
    ) {
    }

    public record ItemMetadataRequest(
            String measurementUnit,
            String sensorTool,
            String standardSpec,
            Map<String, Map<String, String>> translations,
            Boolean safetyCritical,
            Boolean multiPoint,
            Integer maxTyreAgeYears,
            Boolean allowFreeTextNote,
            Integer sortOrder,
            String guideImageId,
            String standardSpecEn,
            String standardSpecAr,
            /** REC-05: null = keep the stored labels; otherwise the full ordered list. */
            List<String> multiPointLabels
    ) {
    }

    public record EvidenceRuleDto(
            String resultCode,
            int minPhotos,
            int minVideos,
            int minNotesChars,
            String requiredEvidenceType,
            Integer minDurationSeconds,
            Integer maxDurationSeconds
    ) {
    }

    public record EvidenceRulesRequest(List<EvidenceRuleDto> rules) {
    }

    public record MeasurementBandDto(
            String fieldCode,
            String unitCode,
            String direction,
            BigDecimal minValue,
            BigDecimal maxValue,
            String resultCode,
            int defaultScore,
            String label,
            int sortOrder,
            Map<String, Map<String, String>> translations,
            String labelEn,
            String labelAr
    ) {
    }

    public record MeasurementBandsRequest(List<MeasurementBandDto> bands) {
    }

    public record IssueFieldDto(
            String id,
            String fieldCode,
            String fieldRole,
            String label,
            String inputType,
            String optionSetCode,
            String unitSetCode,
            Boolean required,
            List<String> requiredForStatuses,
            BigDecimal minValue,
            BigDecimal maxValue,
            Integer decimalPlaces,
            String dependsOnFieldCode,
            String dependsOnValueCode,
            Boolean allowMultiple,
            Boolean allowFreeText,
            Integer sortOrder,
            List<String> allowedValues,
            Map<String, Map<String, String>> translations,
            String labelEn,
            String labelAr
    ) {
    }

    public record IssueFieldsRequest(List<IssueFieldDto> fields) {
    }

    public record ItemConfigDto(
            ItemMetadataDto metadata,
            List<EvidenceRuleDto> evidenceRules,
            List<IssueFieldDto> issueFields,
            List<MeasurementBandDto> measurementBands
    ) {
    }

    /**
     * C3-03: the whole authoring draft in one payload. Every part is optional
     * (null = leave unchanged) so the same endpoint serves a partial
     * save-as-draft and the full final save. {@code expectedVersion} is the
     * {@code rowVersion} the client loaded; a mismatch is a 409
     * VERSION_CONFLICT instead of a silent overwrite.
     */
    public record AssembledItemSaveRequest(
            Integer expectedVersion,
            ItemMetadataRequest metadata,
            String label,
            String instruction,
            List<EvidenceRuleDto> evidenceRules,
            List<IssueFieldDto> issueFields,
            List<MeasurementBandDto> measurementBands
    ) {
    }

    /** Saved config plus the new optimistic token for the next save. */
    public record AssembledItemSaveResponse(ItemConfigDto config, int rowVersion) {
    }

    public record OptionValueDto(
            String id,
            String code,
            String label,
            String status,
            int sortOrder,
            String metadataJson,
            Map<String, Map<String, String>> translations,
            String labelEn,
            String labelAr,
            String labelKey
    ) {
    }

    public record OptionSetDto(
            String id,
            String code,
            String name,
            String status,
            int sortOrder,
            String setKind,
            String domainKey,
            boolean codeLocked,
            long valuesCount,
            List<OptionValueDto> values,
            Map<String, Map<String, String>> translations,
            String nameEn,
            String nameAr,
            OptionSetCapabilities capabilities,
            /**
             * O5-01: owning organisation id; null/blank = platform-global
             * (visible to every tenant, writable by platform admins only).
             */
            String organisationId
    ) {

        public OptionSetDto withCapabilities(OptionSetCapabilities caps) {
            return new OptionSetDto(id, code, name, status, sortOrder, setKind, domainKey,
                    codeLocked, valuesCount, values, translations, nameEn, nameAr, caps,
                    organisationId);
        }
    }

    /**
     * O1-01: server-computed write capabilities for one set and caller.
     * Clients render only allowed actions - no hardcoded lock lists.
     * {@code lockedReason} is one of BACKEND_DEFINED (STATUS/ENUM),
     * CODES_LOCKED (backend-owned catalogue codes) or READ_ONLY_ROLE.
     */
    public record OptionSetCapabilities(
            boolean canCreate,
            boolean canEdit,
            boolean canRetire,
            boolean canAddValue,
            boolean canEditValue,
            boolean canRetireValue,
            boolean canReorderValues,
            boolean canDuplicate,
            String lockedReason
    ) {

        /** Repository/test view where no caller is known. */
        public static OptionSetCapabilities readOnly(String kind, boolean codeLocked) {
            return of(kind, codeLocked, false);
        }

        public static OptionSetCapabilities of(String kind, boolean codeLocked, boolean canWrite) {
            boolean business = isBusinessKind(kind);
            boolean writable = canWrite && business && !codeLocked;
            String lockedReason = !business ? "BACKEND_DEFINED"
                    : codeLocked ? "CODES_LOCKED"
                    : !canWrite ? "READ_ONLY_ROLE" : null;
            return new OptionSetCapabilities(
                    canWrite && business,
                    writable,
                    writable,
                    writable,
                    canWrite && business,
                    writable,
                    canWrite && business,
                    writable,
                    lockedReason);
        }

        /**
         * BUSINESS and CHECKLIST are the admin-managed kinds; legacy rows
         * without a kind default to CHECKLIST. STATUS/ENUM are backend-locked.
         */
        public static boolean isBusinessKind(String kind) {
            if (kind == null || kind.isBlank()) {
                return true;
            }
            String normalized = kind.trim().toUpperCase(java.util.Locale.ROOT);
            return "BUSINESS".equals(normalized) || "CHECKLIST".equals(normalized);
        }
    }

    /**
     * @param code   legacy explicit code - accepted during the client
     *               transition, never regenerated; absent means the backend
     *               generates one (DEC-01)
     * @param copyOf optional source id for a duplicate: the backend mints the
     *               {@code _COPY} family code from it instead of a plain one
     */
    public record OptionSetRequest(
            String code,
            String name,
            Integer sortOrder,
            Map<String, Map<String, String>> translations,
            String nameEn,
            String nameAr,
            String status,
            String setKind,
            String domainKey,
            String copyOf
    ) {
    }

    public record OptionValueRequest(
            String code,
            String label,
            Integer sortOrder,
            String metadataJson,
            Map<String, Map<String, String>> translations,
            String labelEn,
            String labelAr,
            String labelKey
    ) {
    }

    public record OptionValueUpdateRequest(
            String label,
            Integer sortOrder,
            String metadataJson,
            Map<String, Map<String, String>> translations,
            String labelEn,
            String labelAr,
            String status,
            String labelKey
    ) {
    }

    public record RetireOptionValueRequest(String replacementCode) {
    }
}
