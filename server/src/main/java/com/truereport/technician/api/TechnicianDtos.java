package com.truereport.technician.api;

import com.truereport.jobs.api.WorkshopJobDtos.TemplateItemDto;

import java.math.BigDecimal;
import java.util.List;

/**
 * Technician inspection API contract. Records are grouped here so the wire
 * shape stays explicit and shared between the controller and service layer.
 */
public final class TechnicianDtos {

    private TechnicianDtos() {
    }

    public record JobSummaryDto(
            String id,
            String reference,
            String status,
            String reviewStatus,
            String templateVersionId,
            String templateName,
            Integer templateVersionNo,
            String assignedTechnicianId,
            String customerName,
            String customerPhone,
            String customerEmail,
            String vehicleVin,
            String vehicleMake,
            String vehicleModel,
            Integer vehicleYear,
            String vehiclePlate,
            Integer odometerValue,
            String odometerUnit,
            String transmission,
            String fuelType,
            String vehicleType,
            String preferredLanguage,
            String scheduledAt,
            String startedAt,
            String assessmentState,
            int completedItems,
            int totalItems,
            int version,
            String assignmentStatus,
            String source) {

        /** JC-02: the create response carries the origin; other paths omit it. */
        public JobSummaryDto withSource(String origin) {
            return new JobSummaryDto(id, reference, status, reviewStatus, templateVersionId,
                    templateName, templateVersionNo, assignedTechnicianId, customerName,
                    customerPhone, customerEmail, vehicleVin, vehicleMake, vehicleModel,
                    vehicleYear, vehiclePlate, odometerValue, odometerUnit, transmission,
                    fuelType, vehicleType, preferredLanguage, scheduledAt, startedAt,
                    assessmentState, completedItems, totalItems, version, assignmentStatus,
                    origin);
        }
    }

    public record AssignmentDecisionRequest(Integer version, String reason) {}

    public record JobPageDto(
            List<JobSummaryDto> items, int page, int size, long total, int totalPages) {
    }

    /**
     * JC-03: one self-service template for the technician picker. Carries the
     * item count plus the detail payload (the workshop template-detail item
     * shape) so the app can prefetch it for offline checklists.
     */
    public record SelfServiceTemplateDto(
            String versionId,
            String templateId,
            String code,
            String scope,
            String name,
            int versionNo,
            int itemCount,
            List<TemplateItemDto> items) {
    }

    public record PinnedDto(
            String templateVersionId, Integer templateVersionNo, String snapshotHash) {
    }

    public record CategoryDto(
            String code, String nameEn, String nameAr, String iconCode, int sortOrder) {
    }

    /**
     * TPL4-01: one ordered stage of the pinned checklist. {@code itemCodes}
     * are the checklist items assigned to it; stages are optional, so an empty
     * list means the template was never staged (pre-TPL4 behaviour).
     * TPL4-02: {@code prerequisiteStageCode} names the stage that must be
     * complete first (null = none).
     */
    public record ChecklistStageDto(
            String code, String nameEn, String nameAr, int sortOrder, List<String> itemCodes,
            String prerequisiteStageCode) {
    }

    public record ScoreBandDto(
            String resultCode, int minScore, int maxScore, int defaultScore,
            String criteriaEn, String criteriaAr) {
    }

    public record EvidenceRuleDto(
            String resultCode, int minPhotos, int minVideos, int minNotesChars,
            String requiredEvidenceType) {
    }

    public record OptionDto(
            String code, String labelEn, String labelAr, int sortOrder, String labelKey,
            String label) {
    }

    public record IssueFieldDto(
            String fieldCode, String fieldRole, String labelEn, String labelAr, String inputType,
            String optionSetCode, List<OptionDto> options, List<String> allowedOptionCodes,
            boolean required, List<String> requiredForStatuses, BigDecimal minValue,
            BigDecimal maxValue, int decimalPlaces, String unitSetCode,
            String dependsOnFieldCode, String dependsOnValueCode, boolean allowMultiple,
            boolean allowFreeText, int sortOrder) {
    }

    public record MeasurementBandDto(
            String fieldCode, String unitCode, String direction, BigDecimal minValue,
            BigDecimal maxValue, String resultCode, int defaultScore, String labelEn,
            String labelAr) {
    }

    public record EvidenceDto(
            String id, String jobId, String itemCode, String type, String status, String mime,
            Long bytes, String sha256, String capturedAt, String captureSource, String deviceId,
            Integer width, Integer height, Long durationMs, String captionEn, String captionAr,
            boolean posterAvailable, String qualityStatus, String contentUrl, String createdAt) {
    }

    public record IssueValueDto(
            String fieldCode, String valueIndex, String optionValueCode, BigDecimal numericValue,
            String unitCode, String textValue) {
    }

    public record MeasurementDto(
            String fieldCode, String valueIndex, BigDecimal numericValue, String unitCode) {
    }

    public record AssessmentDto(
            String id, String itemCode, String itemVersionId, String resultCode,
            String severityCode, Integer score, String suggestedResultCode,
            Integer suggestedScore, String bandResultCode, String state, Long clientRevision,
            Long serverRevision, String notesEn, String notesAr, String reasonCode, int version,
            List<IssueValueDto> issueValues, List<MeasurementDto> measurements,
            List<EvidenceDto> evidence, String reportLine,
            // TCH-01: the reason stored with a manual score override (null = none).
            String scoreOverrideReason) {
    }

    public record ChecklistItemDto(
            String itemCode, String itemVersionId, String categoryCode, int sortOrder,
            String labelEn, String labelAr, String instructionEn, String instructionAr,
            String standardSpecEn, String standardSpecAr, String measurementUnit,
            String sensorTool, boolean safetyCritical, boolean multiPoint,
            List<String> multiPointIndexes, boolean allowFreeTextNote, String noteRequirement,
            List<String> resultOptions, List<ScoreBandDto> scoreBands,
            List<EvidenceRuleDto> evidenceRules, List<IssueFieldDto> issueFields,
            List<MeasurementBandDto> measurementBands, AssessmentDto assessment,
            String label, String instruction, String standardSpec,
            // TPL4-01: stage grouping (null/0 when the pinned template has no
            // stages). stageName is resolved in the active request language.
            String stageCode, String stageName, int stageOrder,
            // TPL4-02: item-configured reason codes for the blocked-reason
            // picker (empty = no taxonomy configured, free text remains).
            List<String> reasonCodes) {
    }

    public record ReviewCommentDto(
            String itemCode, String comment, int revision, String createdAt) {}

    public record ProgressDto(int completed, int total) {
    }

    public record ChecklistDto(
            JobSummaryDto job,
            PinnedDto pinned,
            List<CategoryDto> categories,
            List<ChecklistItemDto> items,
            ProgressDto progress,
            Long serverRevision,
            List<ReviewCommentDto> reviewComments,
            List<ChecklistStageDto> stages) {}

    public record AssessmentRequest(
            Integer baseVersion, Long clientRevision, String resultCode, Integer score,
            String severityCode, String notesEn, String notesAr, String reasonCode,
            List<IssueValueDto> issueValues, List<MeasurementDto> measurements,
            // TCH-01: required when the submitted score overrides the resolved
            // band/measurement/default suggestion; older clients omit it.
            String scoreOverrideReason) {

        /** Pre-TCH-01 arity: callers that carry no score-override reason. */
        public AssessmentRequest(Integer baseVersion, Long clientRevision, String resultCode,
                                 Integer score, String severityCode, String notesEn,
                                 String notesAr, String reasonCode,
                                 List<IssueValueDto> issueValues,
                                 List<MeasurementDto> measurements) {
            this(baseVersion, clientRevision, resultCode, score, severityCode, notesEn,
                    notesAr, reasonCode, issueValues, measurements, null);
        }
    }

    public record SummaryDto(
            String jobId, String status, int itemsAssessed, int itemsTotal, Integer score,
            String gradeCode, boolean safetyCapApplied, String safetyCapReason,
            List<BlockerDto> blockers, List<BlockerDto> warnings, List<ConflictDto> conflicts,
            boolean hasVehiclePhoto) {
    }

    public record BlockerDto(
            String code, String itemCode, String messageEn) {
    }

    public record ReviewDto(
            String jobId, String status, List<BlockerDto> blockers, List<BlockerDto> warnings,
            List<AssessmentDto> findings, List<ConflictDto> conflicts) {
    }

    public record SignatureRequest(
            String signerName, String deviceId, String method, String signatureBase64, String mime) {
    }

    public record SignatureDto(
            String jobId, String signerName, String signedAt, String deviceId, String method,
            String signatureHash) {
    }

    public record CompleteRequest(Long clientRevision) {
    }

    public record CompleteDto(
            String jobId, String status, String completedAt, Integer score, String gradeCode,
            boolean safetyCapApplied, List<BlockerDto> blockers) {
    }

    public record EvidenceInitRequest(
            String type, String mime, Long bytes, String sha256, String capturedAt,
            String captureSource, String deviceId, Integer width, Integer height, Long durationMs,
            String captionEn, String captionAr, String posterBase64,
            // M1-12: the pinned snapshot hash the evidence was captured against
            // (optional - older clients omit it and keep the previous behaviour).
            String snapshotHash) {

        /** Pre-M1-12 arity: callers that do not carry a snapshot hash. */
        public EvidenceInitRequest(String type, String mime, Long bytes, String sha256,
                                   String capturedAt, String captureSource, String deviceId,
                                   Integer width, Integer height, Long durationMs,
                                   String captionEn, String captionAr, String posterBase64) {
            this(type, mime, bytes, sha256, capturedAt, captureSource, deviceId, width, height,
                    durationMs, captionEn, captionAr, posterBase64, null);
        }
    }

    public record EvidenceCompleteRequest(
            String captionEn, String captionAr, String posterBase64) {
    }

    public record SyncMutation(
            String idempotencyKey, String itemCode, Integer baseVersion, Long clientRevision,
            String resultCode, Integer score, String severityCode, String notesEn, String notesAr,
            String reasonCode, List<IssueValueDto> issueValues, List<MeasurementDto> measurements,
            // M1-12: the pinned snapshot hash the op was produced against
            // (optional - older clients omit it and keep the previous behaviour).
            String snapshotHash,
            // TCH-01: the reason stored with a manual score override.
            String scoreOverrideReason) {

        /** Pre-M1-12 arity: callers that do not carry a snapshot hash. */
        public SyncMutation(String idempotencyKey, String itemCode, Integer baseVersion,
                            Long clientRevision, String resultCode, Integer score,
                            String severityCode, String notesEn, String notesAr,
                            String reasonCode, List<IssueValueDto> issueValues,
                            List<MeasurementDto> measurements) {
            this(idempotencyKey, itemCode, baseVersion, clientRevision, resultCode, score,
                    severityCode, notesEn, notesAr, reasonCode, issueValues, measurements,
                    null, null);
        }
    }

    public record SyncRequest(Long clientRevision, List<SyncMutation> mutations) {
    }

    public record SyncResult(
            List<AssessmentDto> applied, List<ConflictDto> conflicts, Integer jobVersion) {
    }

    public record ConflictDto(
            String itemCode, Long clientRevision, Long serverRevision, String serverPayloadJson,
            String clientPayloadJson) {
    }

    /**
     * Server-side view of an open sync conflict (additive, QD-4). The
     * technician app keys its local outbox by id; this endpoint lets the
     * conflicts screen confirm the server state per item while online.
     */
    public record ConflictDetailDto(
            String itemCode, Long clientRevision, Long serverRevision, String state,
            String createdAt) {
    }

    public record ResolveConflictRequest(String resolution) {
    }
}
