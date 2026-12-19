package com.truereport.templates.config;

import java.util.List;
import java.util.Map;

public final class PlatformTemplateDtos {

    private PlatformTemplateDtos() {
    }

    public record TemplateSummaryDto(
            String id,
            String code,
            String name,
            String description,
            String status,
            String currentPublishedVersionId,
            int versionCount,
            Integer currentVersionNo,
            List<TemplateVersionSummaryDto> versions,
            List<TemplateCategoryDto> categories,
            Map<String, Map<String, String>> translations,
            // FIX.4/IMP-09: pending-approval submitter (null unless a version
            // is PENDING_APPROVAL). submittedBy is a display name/email.
            String submittedById,
            String submittedBy,
            String submittedAt,
            // TPL3-02: usage by jobs (never null; NONE when unused).
            TemplateUsageDto usage
    ) {
    }

    /**
     * TPL3-02: how jobs use a template. {@code jobCount} counts every job
     * pinned to any version of the template ({@code platform_jobs.template_version_id});
     * checklist rows reference the same job + version, so they are not
     * counted twice. {@code activeJobCount} counts the pinned jobs still in an
     * in-flight status ({@link com.truereport.shared.taxonomy.JobStatuses#OPEN}),
     * {@code lastUsedAt} is the latest job creation time (ISO local datetime,
     * null when never used) and {@code inUse} is {@code activeJobCount > 0}.
     *
     * <p>Informational only: there is no retire-in-use guard today - retiring
     * is still allowed while in use (the redesign shows an impact card
     * instead), and after retirement {@code TemplateAvailability} already
     * blocks new jobs.</p>
     */
    public record TemplateUsageDto(
            int jobCount,
            int activeJobCount,
            String lastUsedAt,
            boolean inUse
    ) {
        public static final TemplateUsageDto NONE = new TemplateUsageDto(0, 0, null, false);
    }

    public record TemplateVersionSummaryDto(
            String id,
            int versionNo,
            String status,
            String publishedAt
    ) {
    }

    public record TemplateVersionDto(
            String id,
            String templateId,
            int versionNo,
            String status,
            String publishedAt,
            String publishedBy,
            boolean selfServiceEnabled,
            int categoryCount,
            int itemCount,
            List<TemplateCategoryDto> categories,
            // TPL4-01: optional stage configuration (empty = no stages = today's
            // behaviour). stagesEnabled is the deployment capability flag (Q141);
            // existing stages stay served and editable-by-replacement when off.
            List<com.truereport.templates.TemplateStageView> stages,
            boolean stagesEnabled
    ) {
    }

    public record TemplateCategoryDto(
            String categoryId,
            String categoryCode,
            String name,
            int sortOrder,
            int itemCount,
            int includedCount,
            boolean included,
            List<TemplateItemDto> items,
            Map<String, Map<String, String>> translations
    ) {
    }

    public record TemplateItemDto(
            String id,
            String itemId,
            String itemVersionId,
            String itemCode,
            String label,
            String categoryId,
            int sortOrder,
            boolean included,
            String itemStatus,
            Map<String, Map<String, String>> translations
    ) {
    }

    public record CreateTemplateRequest(
            String code,
            String name,
            String description,
            Map<String, Map<String, String>> translations
    ) {
    }

    public record UpdateTemplateRequest(
            String name,
            String description,
            Map<String, Map<String, String>> translations
    ) {
    }

    public record TemplateCategoryRequest(
            String categoryId,
            Boolean included,
            Integer sortOrder
    ) {
    }

    public record TemplateCategoriesRequest(
            List<TemplateCategoryRequest> categories
    ) {
    }

    public record TemplateItemRequest(
            String categoryId,
            String itemVersionId,
            Boolean included,
            Integer sortOrder
    ) {
    }

    public record TemplateItemsRequest(
            List<TemplateItemRequest> items
    ) {
    }

    /**
     * TPL4-01: full stage configuration of one template version. An empty
     * list clears stages; each stage carries its existing server id (null for
     * a new one) and the item versions assigned to it.
     */
    public record TemplateStagesRequest(
            List<com.truereport.templates.TemplateStageRequest> stages
    ) {
    }

    /** JC-03: technician self-service opt-in toggle for one template version. */
    public record TemplateSelfServiceRequest(
            Boolean enabled
    ) {
    }

    public record ChangeRequestDto(
            String id,
            String entityType,
            String entityId,
            String actionCode,
            String status,
            String proposedBy
    ) {
    }
}
