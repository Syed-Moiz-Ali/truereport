package com.truereport.masterdata.config;

import com.truereport.masterdata.api.ItemDetailDto;
import com.truereport.masterdata.config.PlatformMasterDtos.AssembledItemSaveRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.AssembledItemSaveResponse;
import com.truereport.masterdata.config.PlatformMasterDtos.EvidenceRuleDto;
import com.truereport.masterdata.config.PlatformMasterDtos.IssueFieldDto;
import com.truereport.masterdata.config.PlatformMasterDtos.ItemConfigDto;
import com.truereport.masterdata.config.PlatformMasterDtos.ItemMetadataDto;
import com.truereport.masterdata.config.PlatformMasterDtos.ItemMetadataRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.MeasurementBandDto;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.masterdata.config.PlatformContentStore.ItemRow;
import com.truereport.masterdata.config.PlatformContentStore.VersionRow;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.measurement.MultiPointLabels;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.OrgPermission;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
public class PlatformItemService {

    private final PlatformContentStore content;
    private final ItemConfigRepository itemConfig;
    private final OptionSetRepository optionSets;
    private final FieldAuditService audit;
    private final DynamicContentTranslations translations;

    public PlatformItemService(PlatformContentStore content,
                               ItemConfigRepository itemConfig,
                               OptionSetRepository optionSets,
                               FieldAuditService audit,
                               DynamicContentTranslations translations) {
        this.content = content;
        this.itemConfig = itemConfig;
        this.optionSets = optionSets;
        this.audit = audit;
        this.translations = translations;
    }

    @Transactional(readOnly = true)
    public ItemMetadataDto metadata(UUID itemId) {
        return metadata(null, itemId);
    }

    /** C6-01: cross-tenant item ids answer the same neutral 404. */
    @Transactional(readOnly = true)
    public ItemMetadataDto metadata(CurrentUser actor, UUID itemId) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireVisible(item.organisationId(), actor);
        VersionRow version = content.currentOrLatestVersion(item).orElseThrow(ApiException::notFound);
        return metadataFrom(version, item.sortOrder());
    }

    @Transactional
    public ItemMetadataDto updateMetadata(CurrentUser actor, UUID itemId,
                                          ItemMetadataRequest request, HttpServletRequest http) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        VersionRow current = content.latestVersion(itemId.toString())
                .orElseThrow(ApiException::notFound);
        if (!"DRAFT".equals(current.status())) {
            throw ApiException.conflict("VERSION_IMMUTABLE",
                    "Metadata can only be edited on a draft version");
        }
        int sortOrder = request.sortOrder() == null ? item.sortOrder() : request.sortOrder();
        if (request.sortOrder() != null) {
            content.updateItemSortOrder(itemId.toString(), sortOrder);
        }
        List<String> multiPointLabels = request.multiPointLabels() == null
                ? current.multiPointLabels()
                : requireMultiPointLabels(request.multiPointLabels());
        String standardSpec = request.translations() != null
                && request.translations().get("standardSpec") != null
                ? translations.source(request.translations(), "standardSpec", current.standardSpec())
                : first(request.standardSpecEn(), current.standardSpec());
        Map<String, String> legacy = new LinkedHashMap<>();
        if (request.standardSpecAr() != null && !request.standardSpecAr().isBlank()) {
            legacy.put("standardSpec", request.standardSpecAr().trim());
        }
        VersionRow updated = content.updateMetadata(itemId, UUID.fromString(current.id()),
                first(request.measurementUnit(), current.measurementUnit()),
                first(request.sensorTool(), current.sensorTool()),
                standardSpec,
                translations.mergeLegacy(request.translations(), legacy),
                request.safetyCritical() == null ? current.safetyCritical() : request.safetyCritical(),
                request.multiPoint() == null ? current.multiPoint() : request.multiPoint(),
                request.maxTyreAgeYears() == null ? current.maxTyreAgeYears() : request.maxTyreAgeYears(),
                request.allowFreeTextNote() == null
                        ? current.allowFreeTextNote() : request.allowFreeTextNote(),
                request.guideImageId() == null ? current.guideImageId() : request.guideImageId(),
                multiPointLabels);
        audit.record(actor, "MASTER_ITEM_METADATA_UPDATED", "MASTER_ITEM_VERSION",
                current.id(), null, updated, null, http);
        return metadataFrom(updated, sortOrder);
    }

    @Transactional(readOnly = true)
    public ItemConfigDto config(UUID itemId, UUID versionId) {
        return config(null, itemId, versionId);
    }

    @Transactional(readOnly = true)
    public ItemConfigDto config(CurrentUser actor, UUID itemId, UUID versionId) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireVisible(item.organisationId(), actor);
        VersionRow version = requireVersion(itemId, versionId);
        return new ItemConfigDto(
                metadataFrom(version, content.item(itemId.toString())
                        .map(ItemRow::sortOrder).orElse(0)),
                itemConfig.evidenceRules(versionId.toString()),
                itemConfig.issueFields(versionId.toString()),
                itemConfig.measurementBands(versionId.toString()));
    }

    /**
     * C3-01: duplicates an item's latest version as an independent DRAFT with
     * a new identity, a {@code _COPY} stable code and a "(copy)" label. Lives
     * server-side (not a client-orchestrated create) so the version payload and
     * every child config row are copied in one transaction with no half-copied
     * item on failure.
     */
    @Transactional
    public ItemDetailDto duplicateItem(CurrentUser actor, UUID itemId,
                                       HttpServletRequest http) {
        ItemRow source = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        UUID owner;
        if (MasterContentOwnership.isPlatformCaller(actor)) {
            // Platform duplicates stay global; tenant-owned sources are read-only.
            MasterContentOwnership.requireWrite(actor, source.organisationId());
            owner = null;
        } else {
            // Duplicate-to-customize: the copy always lands in the session org.
            actor.requireOrgPermission(OrgPermission.ORG_MASTER_CONTENT);
            MasterContentOwnership.requireVisible(source.organisationId(), actor);
            owner = actor.requireOrg();
        }
        String stableCode = duplicateCode(source.stableCode());
        ItemDetailDto detail = content.duplicateItem(itemId, stableCode, owner);
        Map<String, Object> after = new LinkedHashMap<>();
        after.put("newItemId", detail.item().id().toString());
        after.put("stableCode", stableCode);
        after.put("organisationId", owner == null ? "GLOBAL" : owner.toString());
        audit.record(actor, "MASTER_ITEM_DUPLICATED", "MASTER_ITEM", itemId.toString(),
                null, after, null, http);
        return detail;
    }

    private String duplicateCode(String sourceCode) {
        String root = sourceCode == null || sourceCode.isBlank() ? "ITEM" : sourceCode.trim();
        for (int n = 1; ; n++) {
            String suffix = n == 1 ? "_COPY" : "_COPY" + n;
            int keep = Math.min(root.length(), 60 - suffix.length());
            String candidate = root.substring(0, keep) + suffix;
            if (content.itemByCode(candidate).isEmpty()) {
                return candidate;
            }
        }
    }

    @Transactional
    public List<EvidenceRuleDto> replaceEvidenceRules(CurrentUser actor, UUID itemId,
                                                     UUID versionId, List<EvidenceRuleDto> rules,
                                                     HttpServletRequest http) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        requireDraft(itemId, versionId);
        validateEvidenceRules(rules);
        itemConfig.replaceEvidenceRules(versionId.toString(), rules);
        audit.record(actor, "MASTER_ITEM_EVIDENCE_RULES_UPDATED", "MASTER_ITEM_VERSION",
                versionId.toString(), null, rules, null, http);
        return itemConfig.evidenceRules(versionId.toString());
    }

    @Transactional
    public List<IssueFieldDto> replaceIssueFields(CurrentUser actor, UUID itemId,
                                                 UUID versionId, List<IssueFieldDto> fields,
                                                 HttpServletRequest http) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        requireDraft(itemId, versionId);
        ConfigValidators.validateIssueFields(fields, optionSets.optionSetCodes(),
                optionSets.fieldScopeBySetCode(), optionSets.tenantOwnerBySetCode());
        itemConfig.replaceIssueFields(versionId.toString(), fields);
        audit.record(actor, "MASTER_ITEM_ISSUE_FIELDS_UPDATED", "MASTER_ITEM_VERSION",
                versionId.toString(), null, fields, null, http);
        return itemConfig.issueFields(versionId.toString());
    }

    @Transactional
    public List<MeasurementBandDto> replaceMeasurementBands(CurrentUser actor, UUID itemId,
                                                           UUID versionId,
                                                           List<MeasurementBandDto> bands,
                                                           HttpServletRequest http) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        requireDraft(itemId, versionId);
        ConfigValidators.validateMeasurementBands(bands);
        itemConfig.replaceMeasurementBands(versionId.toString(), bands);
        audit.record(actor, "MASTER_ITEM_MEASUREMENT_BANDS_UPDATED", "MASTER_ITEM_VERSION",
                versionId.toString(), null, bands, null, http);
        return itemConfig.measurementBands(versionId.toString());
    }

    /**
     * C3-03: saves the assembled authoring draft - metadata, source text and
     * every config list - in ONE transaction behind an optimistic version
     * check. Every part is optional so a partial draft save at any step uses
     * the same write path as the final one; field issues are prefixed with the
     * owning part ({@code metadata.}, {@code source.}, {@code evidenceRules},
     * {@code issueFields}, {@code measurementBands}) so the editor can route
     * each one back to its step.
     */
    @Transactional
    public AssembledItemSaveResponse saveAssembled(CurrentUser actor, UUID itemId, UUID versionId,
                                                   AssembledItemSaveRequest request,
                                                   HttpServletRequest http) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        VersionRow current = requireDraft(itemId, versionId);
        if (request.expectedVersion() != null) {
            // Row lock first: a stale save is a 409 before any validation copy
            // is shown against data the client has not seen.
            content.requireVersion(versionId.toString(), request.expectedVersion());
        }
        validateAssembled(request);

        if (request.metadata() != null) {
            applyMetadata(itemId, versionId, current, request.metadata());
        }
        if (request.label() != null || request.instruction() != null) {
            content.updateTranslation(itemId, versionId, translations.defaultCode(),
                    request.label() == null ? safe(current.label()) : request.label().trim(),
                    request.instruction() == null
                            ? safe(current.instruction()) : request.instruction().trim());
        }
        if (request.evidenceRules() != null) {
            itemConfig.replaceEvidenceRules(versionId.toString(), request.evidenceRules());
        }
        if (request.issueFields() != null) {
            itemConfig.replaceIssueFields(versionId.toString(), request.issueFields());
        }
        if (request.measurementBands() != null) {
            itemConfig.replaceMeasurementBands(versionId.toString(),
                    request.measurementBands());
        }

        Map<String, Object> saved = new LinkedHashMap<>();
        if (request.metadata() != null) saved.put("metadata", true);
        if (request.label() != null) saved.put("label", true);
        if (request.instruction() != null) saved.put("instruction", true);
        if (request.evidenceRules() != null) {
            saved.put("evidenceRules", request.evidenceRules().size());
        }
        if (request.issueFields() != null) {
            saved.put("issueFields", request.issueFields().size());
        }
        if (request.measurementBands() != null) {
            saved.put("measurementBands", request.measurementBands().size());
        }
        audit.record(actor, "MASTER_ITEM_DRAFT_SAVED", "MASTER_ITEM_VERSION",
                versionId.toString(), null, saved, null, http);

        VersionRow updated = content.version(versionId.toString())
                .orElseThrow(ApiException::notFound);
        return new AssembledItemSaveResponse(config(itemId, versionId), updated.rowVersion());
    }

    private void applyMetadata(UUID itemId, UUID versionId, VersionRow current,
                               ItemMetadataRequest request) {
        if (request.sortOrder() != null) {
            content.updateItemSortOrder(itemId.toString(), request.sortOrder());
        }
        String standardSpec = request.translations() != null
                && request.translations().get("standardSpec") != null
                ? translations.source(request.translations(), "standardSpec",
                        current.standardSpec())
                : first(request.standardSpecEn(), current.standardSpec());
        Map<String, String> legacy = new LinkedHashMap<>();
        if (request.standardSpecAr() != null && !request.standardSpecAr().isBlank()) {
            legacy.put("standardSpec", request.standardSpecAr().trim());
        }
        content.updateMetadata(itemId, versionId,
                first(request.measurementUnit(), current.measurementUnit()),
                first(request.sensorTool(), current.sensorTool()),
                standardSpec,
                translations.mergeLegacy(request.translations(), legacy),
                request.safetyCritical() == null
                        ? current.safetyCritical() : request.safetyCritical(),
                request.multiPoint() == null ? current.multiPoint() : request.multiPoint(),
                request.maxTyreAgeYears() == null
                        ? current.maxTyreAgeYears() : request.maxTyreAgeYears(),
                request.allowFreeTextNote() == null
                        ? current.allowFreeTextNote() : request.allowFreeTextNote(),
                request.guideImageId() == null
                        ? current.guideImageId() : request.guideImageId(),
                request.multiPointLabels() == null
                        ? current.multiPointLabels()
                        : requireMultiPointLabels(request.multiPointLabels()));
    }

    /**
     * Collects EVERY part's issues instead of stopping at the first, so one
     * response can light up all offending steps. Part validators keep their
     * existing error codes; their issues are re-prefixed by part.
     */
    private void validateAssembled(AssembledItemSaveRequest request) {
        List<FieldIssue> issues = new ArrayList<>();
        if (request.label() != null && request.label().isBlank()) {
            issues.add(FieldIssue.of("source.label", "LABEL_REQUIRED",
                    "validation.required"));
        }
        ItemMetadataRequest meta = request.metadata();
        if (meta != null) {
            if (meta.maxTyreAgeYears() != null && meta.maxTyreAgeYears() < 0) {
                issues.add(FieldIssue.of("metadata.maxTyreAgeYears", "NEGATIVE_VALUE",
                        "error.validation.failed"));
            }
            if (meta.sortOrder() != null && meta.sortOrder() < 0) {
                issues.add(FieldIssue.of("metadata.sortOrder", "NEGATIVE_VALUE",
                        "error.validation.failed"));
            }
            if (meta.multiPointLabels() != null) {
                try {
                    MultiPointLabels.normalize(meta.multiPointLabels());
                } catch (IllegalArgumentException invalid) {
                    issues.add(new FieldIssue("metadata.multiPointLabels",
                            "MULTI_POINT_LABELS_INVALID", "error.validation.failed",
                            invalid.getMessage(), null));
                }
            }
        }
        collectPartIssues(issues, "evidenceRules",
                () -> validateEvidenceRules(request.evidenceRules()));
        collectPartIssues(issues, "issueFields",
                () -> ConfigValidators.validateIssueFields(request.issueFields(),
                        optionSets.optionSetCodes(), optionSets.fieldScopeBySetCode(),
                        optionSets.tenantOwnerBySetCode()));
        collectPartIssues(issues, "measurementBands",
                () -> ConfigValidators.validateMeasurementBands(request.measurementBands()));
        if (!issues.isEmpty()) {
            throw ApiException.validation("ITEM_DRAFT_INVALID",
                    "The assembled draft has invalid fields", issues);
        }
    }

    private static void collectPartIssues(List<FieldIssue> issues, String part,
                                          Runnable validator) {
        try {
            validator.run();
        } catch (ApiException error) {
            if (error.issues().isEmpty()) {
                issues.add(FieldIssue.of(part, error.code(), error.messageKey()));
                return;
            }
            for (FieldIssue issue : error.issues()) {
                issues.add(new FieldIssue(part + "." + issue.field(), issue.code(),
                        issue.messageKey(), issue.messageEn(), issue.detail()));
            }
        }
    }

    private static void validateEvidenceRules(List<EvidenceRuleDto> rules) {
        if (rules == null) {
            return;
        }
        for (EvidenceRuleDto rule : rules) {
            if (!ConfigValidators.RESULT_CODES.contains(rule.resultCode())) {
                throw ApiException.unprocessable("EVIDENCE_RULES_INVALID", "Invalid result code");
            }
            if (rule.requiredEvidenceType() != null
                    && !ConfigValidators.EVIDENCE_TYPES.contains(rule.requiredEvidenceType())) {
                throw ApiException.unprocessable("EVIDENCE_RULES_INVALID", "Invalid evidence type");
            }
            Integer minDuration = rule.minDurationSeconds();
            Integer maxDuration = rule.maxDurationSeconds();
            if ((minDuration != null && minDuration <= 0)
                    || (maxDuration != null && maxDuration <= 0)) {
                throw ApiException.unprocessable("EVIDENCE_RULES_INVALID",
                        "Evidence durations must be positive seconds or null");
            }
            if (minDuration != null && maxDuration != null && minDuration >= maxDuration) {
                throw ApiException.unprocessable("EVIDENCE_RULES_INVALID",
                        "minDurationSeconds must be less than maxDurationSeconds");
            }
        }
    }

    private static String safe(String value) {
        return value == null ? "" : value;
    }

    @Transactional
    public void reorderItems(List<String> orderedIds) {
        if (orderedIds != null) {
            content.reorderItems(orderedIds);
        }
    }

    @Transactional(readOnly = true)
    public void assertPublishable(UUID itemId, UUID versionId) {
        VersionRow version = requireVersion(itemId, versionId);
        if (!version.safetyCritical()) {
            return;
        }
        List<EvidenceRuleDto> rules = itemConfig.evidenceRules(versionId.toString());
        boolean failRule = rules.stream().anyMatch(rule ->
                "DEFECT_FOUND".equals(rule.resultCode())
                        && rule.minPhotos() >= 2 && rule.minVideos() >= 1);
        if (!failRule) {
            throw ApiException.unprocessable("SAFETY_EVIDENCE_REQUIRED",
                    "Safety-critical items require FAIL evidence rules (2 photos + 1 video)");
        }
        if (version.measurementUnit() != null && !version.measurementUnit().isBlank()
                && itemConfig.measurementBands(versionId.toString()).isEmpty()) {
            throw ApiException.unprocessable("SAFETY_MEASUREMENT_BANDS_REQUIRED",
                    "Numeric safety-critical items require measurement bands");
        }
    }

    private VersionRow requireVersion(UUID itemId, UUID versionId) {
        VersionRow version = content.version(versionId.toString()).orElseThrow(ApiException::notFound);
        if (!version.itemId().equals(itemId.toString())) {
            throw ApiException.notFound();
        }
        return version;
    }

    private VersionRow requireDraft(UUID itemId, UUID versionId) {
        return content.requireDraft(itemId, versionId);
    }

    private ItemMetadataDto metadataFrom(VersionRow version, int sortOrder) {
        String source = version.standardSpec() == null ? "" : version.standardSpec();
        String translatedAr = translations.resolve("ITEM", version.id(), "standardSpec", "ar", source);
        Map<String, Map<String, String>> fieldTranslations = translations.view(
                "ITEM", version.id(), Map.of("standardSpec", source));
        return new ItemMetadataDto(version.itemId(), version.measurementUnit(),
                version.sensorTool(), source,
                version.safetyCritical(), version.multiPoint(), version.maxTyreAgeYears(),
                version.allowFreeTextNote(), sortOrder, version.guideImageId(),
                fieldTranslations, source, translatedAr, version.multiPointLabels());
    }

    private static List<String> requireMultiPointLabels(List<String> labels) {
        try {
            return MultiPointLabels.normalize(labels);
        } catch (IllegalArgumentException invalid) {
            throw ApiException.unprocessable("MULTI_POINT_LABELS_INVALID",
                    "Invalid measurement points: " + invalid.getMessage());
        }
    }

    private static String first(String value, String fallback) {
        return value == null || value.isBlank() ? fallback : value;
    }

    @SuppressWarnings("unused")
    private static Map<String, Object> empty() {
        return Map.of();
    }
}

