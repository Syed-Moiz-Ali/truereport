package com.truereport.templates.config;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.shared.taxonomy.TemplateStatuses;
import com.truereport.templates.config.PlatformTemplateDtos.ChangeRequestDto;
import com.truereport.templates.config.PlatformTemplateDtos.CreateTemplateRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateSummaryDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateVersionDto;
import com.truereport.templates.config.PlatformTemplateDtos.UpdateTemplateRequest;
import com.truereport.templates.config.TemplateRepository.VersionRow;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Optional;

@Service
public class PlatformTemplateService {

    private final TemplateRepository templates;
    private final FieldAuditService audit;
    private final TranslationGate translationGate;
    private final DynamicContentTranslations translations;

    private final ObjectMapper objectMapper;
    private final com.truereport.shared.i18n.ContentAuthoring authoring;
    private final com.truereport.shared.i18n.TranslationReviewGate reviewGate;

    public PlatformTemplateService(
            TemplateRepository templates,
            FieldAuditService audit,
            ObjectMapper objectMapper,
            TranslationGate translationGate,
            DynamicContentTranslations translations,
            com.truereport.shared.i18n.ContentAuthoring authoring,
            com.truereport.shared.i18n.TranslationReviewGate reviewGate) {
        this.templates = templates;
        this.audit = audit;

        this.objectMapper = objectMapper;
        this.translationGate = translationGate;
        this.translations = translations;
        this.authoring = authoring;
        this.reviewGate = reviewGate;
    }

    @Transactional(readOnly = true)
    public List<TemplateSummaryDto> list() {
        return list(false);
    }

    public List<TemplateSummaryDto> list(boolean publishedOnly) {
        return templates.findAll(publishedOnly);
    }

    @Transactional(readOnly = true)
    public List<TemplateSummaryDto> list(boolean publishedOnly, String status) {
        String normalized = status == null || status.isBlank()
                ? null : status.trim().toUpperCase(java.util.Locale.ROOT);
        if (normalized != null && !TemplateStatuses.PENDING_APPROVAL.equals(normalized)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_STATUS_FILTER",
                    "error.filter.invalid", "Invalid status filter");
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
        latest.ifPresent(version -> templates.copyItems(version.id(), versionId));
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
        templates.replaceItems(versionId, requests);
        audit.record(actor, "TEMPLATE_ITEMS_REPLACED", "TEMPLATE_VERSION", versionId, null,
                Map.of("itemCount", requests.size()), null, null);
        return templates.findVersion(templateId, versionId)
                .orElseThrow(PlatformTemplateService::notFound);
    }

    @Transactional
    public TemplateSummaryDto publish(CurrentUser actor, String templateId, String versionId) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        TemplateSummaryDto template = detail(templateId);
        VersionRow version = requireVersion(templateId, versionId);
        if (!"DRAFT".equals(version.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "VERSION_IMMUTABLE",
                    "error.template.versionImmutable",
                    "Only draft versions can be published");
        }
        if (templates.countCategories(versionId) <= 0 || templates.countItems(versionId) <= 0) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TEMPLATE_ITEMS_REQUIRED",
                    "error.template.itemsRequired",
                    "A template must contain at least one category with one included item before it can be published");
        }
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
        String actorId = actor.userId().toString();
        String payload = json(Map.of(
                "proposedBy", actorId,
                "templateId", templateId,
                "versionId", versionId,
                "versionNo", version.versionNo()));
        String requestId = templates.createPendingChangeRequest(
                "TEMPLATE_VERSION", versionId, "PUBLISH", payload, actorId);
        templates.updateVersionStatus(versionId, "PENDING_APPROVAL", null);
        audit.record(actor, "TEMPLATE_PUBLISH_REQUESTED", "TEMPLATE_VERSION", versionId,
                Map.of("status", "DRAFT"),
                Map.of("status", "PENDING_APPROVAL", "changeRequestId", requestId), null, null);
        return detail(templateId);
    }

    @Transactional
    public TemplateSummaryDto approve(CurrentUser actor, String templateId, String versionId) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        TemplateSummaryDto template = detail(templateId);
        VersionRow version = requireVersion(templateId, versionId);
        ChangeRequestDto request = requirePendingPublishRequest(versionId);
        String actorId = actor.userId().toString();
        if (request.proposedBy() != null && request.proposedBy().equals(actorId)) {
            throw new ApiException(HttpStatus.CONFLICT, "MAKER_CHECKER_SELF_APPROVAL",
                    "error.makerChecker.selfApproval",
                    "The proposer of a change cannot approve it");
        }
        requireTemplateAndItemTranslations(templateId, versionId);
        templates.updateVersionStatus(versionId, "PUBLISHED", actorId);
        templates.retirePriorPublishedVersions(templateId, versionId);
        templates.setCurrentPublishedVersion(templateId, versionId);
        templates.setTemplateStatus(templateId, "ACTIVE");
        templates.approveChangeRequest(request.id(), actorId);
        audit.record(actor, "TEMPLATE_PUBLISHED", "TEMPLATE_VERSION", versionId,
                Map.of("status", "PENDING_APPROVAL"),
                Map.of("status", "PUBLISHED", "templateId", templateId, "versionId", versionId),
                null, null);
        return detail(templateId);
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

    private String json(Object value) {
        try {
            return objectMapper.writeValueAsString(value);
        } catch (JsonProcessingException ex) {
            throw new IllegalStateException("Unable to serialize change request payload", ex);
        }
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
}

