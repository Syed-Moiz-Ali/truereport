package com.truereport.templates.config;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.MasterContentService;
import com.truereport.masterdata.api.PublishedItemDto;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.shared.taxonomy.TemplateStatuses;
import com.truereport.templates.TemplatePublishGovernance;
import com.truereport.templates.TemplateStageRequest;
import com.truereport.templates.TemplateStageSettings;
import com.truereport.templates.TemplateStageStore;
import com.truereport.templates.TemplateStageValidator;
import com.truereport.templates.TemplateStageView;
import com.truereport.templates.config.PlatformTemplateDtos.ChangeRequestDto;
import com.truereport.templates.config.PlatformTemplateDtos.CreateTemplateRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateSummaryDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateVersionDto;
import com.truereport.templates.config.PlatformTemplateDtos.UpdateTemplateRequest;
import com.truereport.templates.config.TemplateRepository.VersionRow;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

@Service
public class PlatformTemplateService {

    private final TemplateRepository templates;
    private final FieldAuditService audit;
    private final TranslationGate translationGate;
    private final DynamicContentTranslations translations;
    private final TemplateStageStore stages;
    private final TemplateStageSettings stageSettings;

    private final com.truereport.shared.i18n.ContentAuthoring authoring;
    private final com.truereport.shared.i18n.TranslationReviewGate reviewGate;
    private final MasterContentService masterContent;

    public PlatformTemplateService(
            TemplateRepository templates,
            FieldAuditService audit,
            TranslationGate translationGate,
            DynamicContentTranslations translations,
            TemplateStageStore stages,
            TemplateStageSettings stageSettings,
            com.truereport.shared.i18n.ContentAuthoring authoring,
            com.truereport.shared.i18n.TranslationReviewGate reviewGate,
            MasterContentService masterContent) {
        this.templates = templates;
        this.audit = audit;

        this.translationGate = translationGate;
        this.translations = translations;
        this.stages = stages;
        this.stageSettings = stageSettings;
        this.authoring = authoring;
        this.reviewGate = reviewGate;
        this.masterContent = masterContent;
    }

    @Transactional(readOnly = true)
    public List<TemplateSummaryDto> list() {
        return list(false);
    }

    public List<TemplateSummaryDto> list(boolean publishedOnly) {
        return templates.findAll(publishedOnly);
    }

    /**
     * TPL3-02: {@code status} accepts the canonical union of both template
     * axes ({@link TemplateStatuses#ALL}) - template status
     * (DRAFT/ACTIVE/RETIRED) and version status
     * (DRAFT/PENDING_APPROVAL/PUBLISHED/RETIRED). The repository matches the
     * value against either axis, so {@code PENDING_APPROVAL} keeps its
     * original version-axis meaning. Unknown values are a 400 that lists the
     * allowed set; blank means no filter.
     */
    @Transactional(readOnly = true)
    public List<TemplateSummaryDto> list(boolean publishedOnly, String status) {
        String normalized = status == null || status.isBlank()
                ? null : status.trim().toUpperCase(java.util.Locale.ROOT);
        if (normalized != null && !TemplateStatuses.ALL.contains(normalized)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_STATUS_FILTER",
                    "error.filter.invalid",
                    "Invalid status filter; allowed: "
                            + String.join(", ", TemplateStatuses.ALL));
        }
        return templates.findAll(publishedOnly, normalized);
    }

    @Transactional(readOnly = true)
    public TemplateSummaryDto detail(String id) {
        return templates.findById(id).orElseThrow(PlatformTemplateService::notFound);
    }

    @Transactional(readOnly = true)
    public TemplateVersionDto version(String templateId, String versionId) {
        requireVersion(templateId, versionId);
        return templates.findVersion(templateId, versionId)
                .orElseThrow(PlatformTemplateService::notFound);
    }

    @Transactional
    public TemplateSummaryDto create(CurrentUser actor, CreateTemplateRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        translationGate.requireNewContentAllowed("Template");
        String code = trimToNull(request.code());
        String name = trimToNull(request.name());
        if (code == null || name == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TEMPLATE_INVALID",
                    "error.template.invalid",
                    "Template code and source name are required");
        }
        if (templates.codeExists(code)) {
            throw new ApiException(HttpStatus.CONFLICT, "TEMPLATE_CODE_EXISTS",
                    "error.template.codeExists", "A template with this code already exists");
        }
        String description = trimToNull(request.description());
        Map<String, Map<String, String>> fields = request.translations() == null
                ? Map.of() : request.translations();
        String id = templates.insertTemplate(code, name, description, fields);
        String versionId = templates.insertVersion(id, 1, "DRAFT");
        authoring.publish("TEMPLATE", id, fields(name, description));
        audit.record(actor, "TEMPLATE_CREATED", "TEMPLATE", id, null,
                Map.of("code", code, "name", name, "draftVersionId", versionId), null, null);
        return detail(id);
    }

    @Transactional
    public TemplateSummaryDto update(CurrentUser actor, String id, UpdateTemplateRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        TemplateSummaryDto before = detail(id);
        if ("RETIRED".equals(before.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "TEMPLATE_RETIRED",
                    "error.template.retired", "Retired templates cannot be edited");
        }
        String name = trimToNull(request.name());
        String description = request.description() == null
                ? before.description()
                : trimToNull(request.description());
        Map<String, Map<String, String>> fields = request.translations() == null
                ? Map.of() : request.translations();
        templates.updateTemplate(id, name, description, fields);
        TemplateSummaryDto after = detail(id);
        authoring.publish("TEMPLATE", id, fields(name, description));
        audit.record(actor, "TEMPLATE_UPDATED", "TEMPLATE", id,
                Map.of("name", before.name()),
                Map.of("name", after.name()),
                null, null);
        return after;
    }

    private static Map<String, String> fields(String name, String description) {
        Map<String, String> fields = new java.util.LinkedHashMap<>();
        if (name != null && !name.isBlank()) {
            fields.put("name", name);
        }
        if (description != null && !description.isBlank()) {
            fields.put("description", description);
        }
        return fields;
    }

    @Transactional
    public TemplateSummaryDto createDraft(CurrentUser actor, String templateId) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        TemplateSummaryDto template = detail(templateId);
        if ("RETIRED".equals(template.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "TEMPLATE_RETIRED",
                    "error.template.retired", "Retired templates cannot be edited");
        }
        Optional<VersionRow> latest = templates.findLatestVersion(templateId);
        if (latest.isPresent() && ("DRAFT".equals(latest.get().status())
                || "PENDING_APPROVAL".equals(latest.get().status()))) {
            throw new ApiException(HttpStatus.CONFLICT, "DRAFT_EXISTS",
                    "error.template.draftExists", "A draft version already exists");
        }
        int versionNo = latest.map(VersionRow::versionNo).orElse(0) + 1;
        String versionId = templates.insertVersion(templateId, versionNo, "DRAFT");
        latest.ifPresent(version -> {
            templates.copyItems(version.id(), versionId);
            stages.copyStages(version.id(), versionId);
        });
        audit.record(actor, "TEMPLATE_DRAFT_CREATED", "TEMPLATE_VERSION", versionId, null,
                Map.of("templateId", templateId, "versionNo", versionNo), null, null);
        return detail(templateId);
    }

    @Transactional
    public TemplateVersionDto replaceCategories(CurrentUser actor, String templateId, String versionId,
                                                List<TemplateCategoryRequest> categories) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        VersionRow version = requireVersion(templateId, versionId);
        if (!"DRAFT".equals(version.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "VERSION_IMMUTABLE",
                    "error.template.versionImmutable",
                    "Only draft versions can be edited");
        }
        List<TemplateCategoryRequest> requests = categories == null ? List.of() : categories;
        templates.replaceCategories(versionId, requests);
        audit.record(actor, "TEMPLATE_CATEGORIES_REPLACED", "TEMPLATE_VERSION", versionId, null,
                Map.of("categoryCount", requests.size()), null, null);
        return templates.findVersion(templateId, versionId)
                .orElseThrow(PlatformTemplateService::notFound);
    }

    @Transactional
    public TemplateVersionDto replaceItems(CurrentUser actor, String templateId, String versionId,
                                           List<TemplateItemRequest> items) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        VersionRow version = requireVersion(templateId, versionId);
        if (!"DRAFT".equals(version.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "VERSION_IMMUTABLE",
                    "error.template.versionImmutable",
                    "Only draft versions can be edited");
        }
        List<TemplateItemRequest> requests = items == null ? List.of() : items;
        requireEligibleRequestItems(actor, requests);
        templates.replaceItems(versionId, requests);
        audit.record(actor, "TEMPLATE_ITEMS_REPLACED", "TEMPLATE_VERSION", versionId, null,
                Map.of("itemCount", requests.size()), null, null);
        return templates.findVersion(templateId, versionId)
                .orElseThrow(PlatformTemplateService::notFound);
    }

    /**
     * TPL4-01: replaces the optional stage configuration of a draft version.
     * Only draft versions are editable (a published version freezes its
     * stages like everything else). Empty list clears stages - the version
     * then behaves exactly as before the feature. The deployment flag gates
     * NEW writes only (Q141); existing stages can always be read and cleared
     * by replacement.
     */
    @Transactional
    public TemplateVersionDto replaceStages(CurrentUser actor, String templateId, String versionId,
                                            List<TemplateStageRequest> stageRequests) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        VersionRow version = requireVersion(templateId, versionId);
        if (!"DRAFT".equals(version.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "VERSION_IMMUTABLE",
                    "error.template.versionImmutable",
                    "Only draft versions can be edited");
        }
        stageSettings.requireEnabledFor(stageRequests == null ? List.of() : stageRequests);
        List<TemplateStageRequest> requests = stageRequests == null ? List.of() : stageRequests;
        Map<String, String> existingCodeById = new LinkedHashMap<>();
        for (TemplateStageView stage : stages.stages(versionId)) {
            existingCodeById.put(stage.id(), stage.code());
        }
        Set<String> versionItemVersionIds = new HashSet<>();
        for (TemplateItemDto item : templates.items(versionId)) {
            versionItemVersionIds.add(item.itemVersionId());
        }
        List<TemplateStageValidator.PlannedStage> planned = TemplateStageValidator.plan(
                requests, existingCodeById, versionItemVersionIds);
        stages.replaceStages(versionId, planned);
        audit.record(actor, "TEMPLATE_STAGES_REPLACED", "TEMPLATE_VERSION", versionId, null,
                Map.of("stageCount", planned.size()), null, null);
        return templates.findVersion(templateId, versionId)
                .orElseThrow(PlatformTemplateService::notFound);
    }

    /**
     * TPL1-02 / Q139: platform publication governance. PLATFORM_OWNER
     * publishes global templates directly (one owner decides, no second
     * checker); PLATFORM_BILLING / PLATFORM_SUPPORT_RO never publish (not
     * content roles - see {@link TemplatePublishGovernance}). The validation
     * ladder is unchanged and shared with the legacy approve path.
     *
     * <p>Template status (DRAFT/ACTIVE/RETIRED) and version status
     * (DRAFT/PENDING_APPROVAL/PUBLISHED/RETIRED) stay separate axes: this
     * method gates on the version axis (DRAFT only) and sets the template
     * axis ACTIVE as its outcome.
     */
    @Transactional
    public TemplateSummaryDto publish(CurrentUser actor, String templateId, String versionId) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        TemplatePublishGovernance.require(TemplatePublishGovernance.Scope.PLATFORM, actor);
        TemplateSummaryDto template = detail(templateId);
        VersionRow version = requireVersion(templateId, versionId);
        if (!"DRAFT".equals(version.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "VERSION_IMMUTABLE",
                    "error.template.versionImmutable",
                    "Only draft versions can be published");
        }
        requirePublishable(actor, templateId, template, versionId);
        publishVersion(actor, templateId, versionId, "DRAFT");
        return detail(templateId);
    }

    /**
     * Completes a publish request created before TPL1-02 (Q139 keeps the
     * change-request tables; new OWNER publishes are direct and never create
     * one). The proposer still cannot approve their own request.
     */
    @Transactional
    public TemplateSummaryDto approve(CurrentUser actor, String templateId, String versionId) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        TemplatePublishGovernance.require(TemplatePublishGovernance.Scope.PLATFORM, actor);
        detail(templateId);
        requireVersion(templateId, versionId);
        ChangeRequestDto request = requirePendingPublishRequest(versionId);
        String actorId = actor.userId().toString();
        if (request.proposedBy() != null && request.proposedBy().equals(actorId)) {
            throw new ApiException(HttpStatus.CONFLICT, "MAKER_CHECKER_SELF_APPROVAL",
                    "error.makerChecker.selfApproval",
                    "The proposer of a change cannot approve it");
        }
        requireEligibleStoredItems(actor, executableItems(versionId));
        TemplateStageValidator.requireCompleteForPublish(stages.stages(versionId),
                executableItems(versionId).stream().map(TemplateItemDto::itemVersionId).toList());
        TemplateStageValidator.requireSatisfiablePrerequisites(stages.stages(versionId));
        requireTemplateAndItemTranslations(templateId, versionId);
        publishVersion(actor, templateId, versionId, "PENDING_APPROVAL");
        templates.approveChangeRequest(request.id(), actorId);
        return detail(templateId);
    }

    /** Publish gate ladder shared by the direct (Q139) and legacy request paths. */
    private void requirePublishable(CurrentUser actor, String templateId,
                                    TemplateSummaryDto template, String versionId) {
        if (templates.countCategories(versionId) <= 0) {
            throw itemsRequired();
        }
        List<TemplateItemDto> executableItems = executableItems(versionId);
        if (executableItems.isEmpty()) {
            throw itemsRequired();
        }
        requireEligibleStoredItems(actor, executableItems);
        TemplateStageValidator.requireCompleteForPublish(stages.stages(versionId),
                executableItems.stream().map(TemplateItemDto::itemVersionId).toList());
        TemplateStageValidator.requireSatisfiablePrerequisites(stages.stages(versionId));
        if (isBlank(template.name())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TEMPLATE_NAME_REQUIRED",
                    "error.template.nameRequired",
                    "A template must have a source-language name before it can be published");
        }
        requireTemplateAndItemTranslations(templateId, versionId);
        if (templates.findPendingChangeRequest("TEMPLATE_VERSION", versionId).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "CHANGE_REQUEST_EXISTS",
                    "error.template.changeRequestExists",
                    "A change request is already pending for this version");
        }
    }

    /**
     * Version-axis transition shared by publish/approve: the version becomes
     * PUBLISHED, prior published versions retire, the template points at it
     * and the template axis becomes ACTIVE. Audited as TEMPLATE_PUBLISHED.
     */
    private void publishVersion(CurrentUser actor, String templateId, String versionId,
                                String fromStatus) {
        String actorId = actor.userId().toString();
        templates.updateVersionStatus(versionId, "PUBLISHED", actorId);
        templates.retirePriorPublishedVersions(templateId, versionId);
        templates.setCurrentPublishedVersion(templateId, versionId);
        templates.setTemplateStatus(templateId, "ACTIVE");
        audit.record(actor, "TEMPLATE_PUBLISHED", "TEMPLATE_VERSION", versionId,
                Map.of("status", fromStatus),
                Map.of("status", "PUBLISHED", "templateId", templateId, "versionId", versionId),
                null, null);
    }

    @Transactional
    public TemplateSummaryDto reject(CurrentUser actor, String templateId, String versionId,
                                     String reason) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        detail(templateId);
        requireVersion(templateId, versionId);
        ChangeRequestDto request = requirePendingPublishRequest(versionId);
        templates.updateVersionStatus(versionId, "DRAFT", null);
        templates.rejectChangeRequest(request.id(), actor.userId().toString(), reason);
        audit.record(actor, "TEMPLATE_PUBLISH_REJECTED", "TEMPLATE_VERSION", versionId,
                Map.of("status", "PENDING_APPROVAL"), Map.of("status", "DRAFT"), reason, null);
        return detail(templateId);
    }

    @Transactional
    public TemplateSummaryDto retire(CurrentUser actor, String templateId) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        TemplateSummaryDto before = detail(templateId);
        if ("RETIRED".equals(before.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "TEMPLATE_RETIRED",
                    "error.template.retired", "Template is already retired");
        }
        templates.retireTemplate(templateId, actor.userId().toString());
        audit.record(actor, "TEMPLATE_RETIRED", "TEMPLATE", templateId,
                Map.of("status", before.status()), Map.of("status", "RETIRED"), null, null);
        return detail(templateId);
    }

    /**
     * FIX.3/D-FF-04: TEMPLATE overlay blockers and item canonical-source
     * blockers are reported in ONE 409 response (all groups at once)
     * instead of failing on the first gate per attempt.
     */
    private void requireTemplateAndItemTranslations(String templateId, String versionId) {
        java.util.List<com.truereport.shared.i18n.TranslationReviewRequiredException.Issue> issues =
                new java.util.ArrayList<>(translationGate.overlayIssues("TEMPLATE", templateId,
                        java.util.List.of("name", "description")));
        issues.addAll(reviewGate.canonicalIssues("ITEM", templates.items(versionId).stream()
                .map(com.truereport.templates.config.PlatformTemplateDtos.TemplateItemDto::itemVersionId)
                .filter(id -> id != null && !id.isBlank())
                .toList()));
        if (!issues.isEmpty()) {
            throw new com.truereport.shared.i18n.TranslationReviewRequiredException(issues);
        }
    }

    /**
     * TPL1-01 (§13/§14): the executable content of a version is exactly the
     * included items inside included categories - the same set the
     * technician execution filter reads. Publish/approve validate that set,
     * never the raw row count.
     */
    private List<TemplateItemDto> executableItems(String versionId) {
        return templates.categories(versionId).stream()
                .filter(TemplateCategoryDto::included)
                .flatMap(category -> category.items().stream())
                .filter(TemplateItemDto::included)
                .toList();
    }

    private void requireEligibleRequestItems(CurrentUser actor, List<TemplateItemRequest> requests) {
        List<FieldIssue> issues = new ArrayList<>();
        for (int index = 0; index < requests.size(); index++) {
            issues.addAll(eligibilityIssues(actor, "items[" + index + "].itemVersionId",
                    requests.get(index).itemVersionId()));
        }
        requireNoIssues(issues);
    }

    private void requireEligibleStoredItems(CurrentUser actor, List<TemplateItemDto> items) {
        List<FieldIssue> issues = new ArrayList<>();
        for (int index = 0; index < items.size(); index++) {
            issues.addAll(eligibilityIssues(actor, "items[" + index + "].itemVersionId",
                    items.get(index).itemVersionId()));
        }
        requireNoIssues(issues);
    }

    /**
     * One rule for every scope: published-item eligibility comes from the
     * same lookup the workshop path uses, ownership from
     * {@link TemplateItemEligibility}. Platform templates are always
     * PLATFORM scope here (the repository filters scope = 'PLATFORM').
     */
    private List<FieldIssue> eligibilityIssues(CurrentUser actor, String field,
                                               String itemVersionId) {
        if (isBlank(itemVersionId)) {
            return List.of(FieldIssue.of(field, "TEMPLATE_ITEM_VERSION_REQUIRED",
                    "error.template.itemVersionRequired"));
        }
        UUID versionId;
        try {
            versionId = UUID.fromString(itemVersionId);
        } catch (IllegalArgumentException invalidId) {
            return List.of(new FieldIssue(field, "TEMPLATE_ITEM_RETIRED",
                    "error.template.itemRetired", null, itemVersionId));
        }
        PublishedItemDto published;
        try {
            published = masterContent.publishedItem(actor, versionId);
        } catch (ApiException exception) {
            if (exception.status() == HttpStatus.NOT_FOUND) {
                return List.of(new FieldIssue(field, "TEMPLATE_ITEM_RETIRED",
                        "error.template.itemRetired", null, itemVersionId));
            }
            throw exception;
        }
        if (!TemplateItemEligibility.permits(TemplateItemEligibility.PLATFORM, null,
                published.organisationId())) {
            return List.of(new FieldIssue(field, "TEMPLATE_ITEM_TENANT_SCOPED",
                    "error.template.itemTenantScoped", null, itemVersionId));
        }
        return List.of();
    }

    private static void requireNoIssues(List<FieldIssue> issues) {
        if (!issues.isEmpty()) {
            throw ApiException.validation("TEMPLATE_ITEMS_INVALID",
                    "One or more template items are not eligible for this template", issues);
        }
    }

    private ChangeRequestDto requirePendingPublishRequest(String versionId) {
        return templates.findPendingChangeRequest("TEMPLATE_VERSION", versionId)
                .filter(request -> "PUBLISH".equals(request.actionCode()))
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT,
                        "CHANGE_REQUEST_NOT_FOUND", "error.template.changeRequestNotFound",
                        "No pending publish request was found for this version"));
    }

    /**
     * JC-03: toggle the technician self-service opt-in. A flag, not content,
     * so it is allowed on any existing version; audited either way.
     */
    @Transactional
    public TemplateVersionDto updateSelfService(CurrentUser actor, String templateId,
                                                String versionId, boolean enabled) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        requireVersion(templateId, versionId);
        templates.updateSelfService(versionId, enabled);
        audit.record(actor, "TEMPLATE_VERSION_SELF_SERVICE_UPDATED", "TEMPLATE_VERSION",
                versionId, null, Map.of("selfServiceEnabled", enabled), null, null);
        return templates.findVersion(templateId, versionId)
                .orElseThrow(PlatformTemplateService::notFound);
    }

    private VersionRow requireVersion(String templateId, String versionId) {
        VersionRow version = templates.findVersionRow(versionId).orElseThrow(
                PlatformTemplateService::notFound);
        if (!version.templateId().equals(templateId)) {
            throw notFound();
        }
        return version;
    }

    private static String trimToNull(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return value.trim();
    }

    private static String nullSafe(String value) {
        return value == null ? "" : value;
    }

    private static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "TEMPLATE_NOT_FOUND",
                "error.template.notFound", "Template not found");
    }

    private static ApiException itemsRequired() {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TEMPLATE_ITEMS_REQUIRED",
                "error.template.itemsRequired",
                "A template must contain at least one category with one included item before it can be published");
    }
}

