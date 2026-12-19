package com.truereport.jobs.api;

import java.util.List;

/**
 * Workshop job API contract. All identifiers are UUIDv7 strings
 * because the clean workshop tables do not use the legacy BINARY(16) keys.
 */
public final class WorkshopJobDtos {

    private WorkshopJobDtos() {
    }

    public record AvailableTemplateDto(
            String versionId,
            String templateId,
            String code,
            String scope,
            String name,
            int versionNo,
            int itemCount
    ) {
    }

    public record TemplateItemDto(
            String itemVersionId,
            String stableCode,
            String label,
            String categoryId,
            String categoryName,
            boolean safetyCritical,
            String measurementUnit,
            int sortOrder
    ) {
    }

    public record TemplateVersionDetailDto(
            String versionId,
            String templateId,
            String code,
            String name,
            int versionNo,
            String status,
            List<TemplateItemDto> items
    ) {
    }

    public record AllowedActionDto(
            String code,
            String labelKey,
            String tone,
            boolean dangerous,
            boolean requiresConsent) {
    }

    public record JobDto(
            String id,
            String reference,
            String status,
            String reviewStatus,
            String publicationStatus,
            String templateVersionId,
            String templateName,
            Integer templateVersionNo,
            String assignedTechnicianId,
            String assignedTechnicianName,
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
            String preferredLanguage,
            String scheduledAt,
            String startedAt,
            String completedAt,
            String approvedAt,
            String publishedAt,
            String cancelledAt,
            String approvedBy,
            String cancelledBy,
            String cancelReason,
            Integer score,
            String gradeCode,
            boolean safetyCapApplied,
            String safetyCapReason,
            boolean consentGranted,
            boolean signaturePresent,
            String createdAt,
            String updatedAt,
            int version,
            List<AllowedActionDto> allowedActions,
            List<String> warnings,
            Integer durationMinutes,
            String acknowledgedAt,
            String closedAt,
            String source,
            String createdByName) {}

    public record HistoryEventDto(
            String fromStatus,
            String toStatus,
            String actorId,
            String actorName,
            String occurredAt,
            String reason) {}

    public record JobPageDto(
            List<JobDto> items,
            int page,
            int size,
            long total,
            int totalPages
    ) {
    }

    public record JobStatusCountsDto(
            long draft,
            long scheduled,
            long assigned,
            long inProgress,
            long pendingReview,
            long approved,
            long published,
            long rejected,
            long cancelled,
            long total,
            long closed) {}

    public record CreateJobRequest(
            String templateVersionId,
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
            String preferredLanguage,
            String scheduledAt,
            String assignedTechnicianId,
            Boolean consentGranted,
            Integer durationMinutes,
            /**
             * M3-02/JC-08: set only by the technician offline-replay path. It
             * relaxes the hard job meter (accepted and flagged as billable
             * overage per §C/D-J4), never suspension, and is ignored for
             * admin creates (§G: online admin creates are always enforced).
             */
            Boolean offlineReplay) {
        public CreateJobRequest(
                String templateVersionId,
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
                String preferredLanguage,
                String scheduledAt,
                String assignedTechnicianId,
                Boolean consentGranted) {
            this(
                    templateVersionId,
                    customerName,
                    customerPhone,
                    customerEmail,
                    vehicleVin,
                    vehicleMake,
                    vehicleModel,
                    vehicleYear,
                    vehiclePlate,
                    odometerValue,
                    odometerUnit,
                    transmission,
                    fuelType,
                    preferredLanguage,
                    scheduledAt,
                    assignedTechnicianId,
                    consentGranted,
                    null,
                    null);
        }
    }

    public record UpdateJobRequest(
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
            String preferredLanguage,
            Integer version
    ) {
    }

    /**
     * Partial update (D6): every field is optional and only provided fields
     * change. Absent version skips the optimistic-lock check; a provided
     * version must match. PUT keeps its full-replace contract.
     */
    public record PatchJobRequest(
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
            String preferredLanguage,
            Integer version
    ) {
    }

    public record AssignTechnicianRequest(
            String technicianId,
            String reason,
            Integer version
    ) {
    }

    public record RescheduleJobRequest(
            String scheduledAt, String reason, Integer version, Integer durationMinutes) {}

    public record UnassignJobRequest(String reason, Integer version) {}

    public record JobConsentRequest(Boolean consentGranted, String reason, Integer version) {
        public JobConsentRequest(Boolean consentGranted, String reason) {
            this(consentGranted, reason, null);
        }
    }

    public record CancelJobRequest(
            String reason,
            Integer version
    ) {
    }

    public record AssignmentDto(
            String id,
            String technicianId,
            String technicianName,
            String assignedBy,
            String assignedAt,
            String unassignedAt,
            String reason,
            String endReason) {}

    /**
     * One authorized evidence row. {@code customerVisible} is the R2-02
     * sharing state and is carried for DOCUMENT evidence only (null for
     * PHOTO/VIDEO, whose public derivatives own that decision).
     */
    public record ReviewEvidenceDto(
            String id,
            String type,
            String status,
            String mime,
            String contentUrl,
            String captionEn,
            String captionAr,
            Boolean customerVisible) {}

    /** R2-02: share or hide one DOCUMENT evidence file on the customer report. */
    public record EvidenceVisibilityRequest(Boolean customerVisible) {}

    public record ReviewFindingDto(
            String itemVersionId,
            String stableCode,
            String label,
            String resultCode,
            Integer score,
            int evidencePhotos,
            int evidenceVideos,
            int evidenceDocuments,
            boolean signaturePresent,
            String completedAt,
            String issueValuesJson,
            List<ReviewEvidenceDto> evidence,
            String notesEn,
            String notesAr) {}

    public record SubmissionFindingDto(
            String itemCode,
            String resultCode,
            Integer score,
            String notesEn,
            String notesAr,
            Object issueValues,
            Object measurements) {}

    public record SubmissionDto(
            int revision,
            String snapshotHash,
            String submittedBy,
            String submittedAt,
            Object score,
            List<SubmissionFindingDto> findings) {}

    public record ReviewDto(
            String jobId,
            String status,
            int itemsAssessed,
            int itemsTotal,
            Integer scorePreview,
            String gradePreview,
            String safetyCapPreview,
            List<ReviewFindingDto> findings,
            List<AllowedActionDto> allowedActions
    ) {
    }

    public record ChecklistItemDto(
            String code, boolean passed, String messageEn, String messageAr) {
        public ChecklistItemDto(String code, boolean passed, String messageEn) {
            this(code, passed, messageEn, null);
        }
    }

    public record PublishChecklistDto(
            String jobId,
            boolean ready,
            List<ChecklistItemDto> items,
            int itemsAssessed,
            int itemsTotal,
            Integer score,
            String gradeCode,
            boolean safetyCapApplied,
            String safetyCapReason,
            boolean consentGranted,
            boolean signaturePresent,
            boolean documentsReady,
            List<AllowedActionDto> allowedActions
    ) {
    }

    public record ApproveJobRequest(
            String reason,
            String safetyCapReason,
            Integer version
    ) {
    }

    public record ItemReviewComment(String itemCode, String comment) {}

    public record RejectJobRequest(
            String reason, Integer version, List<ItemReviewComment> itemComments) {
        public RejectJobRequest(String reason, Integer version) {
            this(reason, version, List.of());
        }
    }

    public record PublishJobRequest(
            Boolean pdfDownloadEnabled
    ) {
    }

    public record ReasonRequest(
            String reason
    ) {
    }

    public record PublicLinkDto(
            String jobId,
            String status,
            String publicUrl,
            String token,
            String qrUrl,
            boolean pdfDownloadEnabled,
            String activatedAt,
            String revokedAt,
            String revocationReason
    ) {
    }

    public record ReportDocumentDto(
            String id,
            String documentTypeCode,
            String nameEn,
            String nameAr,
            String language,
            String status,
            Long bytes,
            String generatedAt,
            String error,
            String downloadUrl
    ) {
    }

    public record NotificationDto(
            String id,
            String type,
            String payloadJson,
            String readAt,
            String createdAt
    ) {
    }

    public record NotificationPageDto(
            List<NotificationDto> items,
            int page,
            int size,
            long total,
            int totalPages,
            long unread
    ) {
    }
}
