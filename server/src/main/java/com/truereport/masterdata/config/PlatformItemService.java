package com.truereport.masterdata.config;

import com.truereport.masterdata.api.ItemDetailDto;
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
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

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
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        VersionRow version = content.currentOrLatestVersion(item).orElseThrow(ApiException::notFound);
        return metadataFrom(version, item.sortOrder());
    }

    @Transactional
    public ItemMetadataDto updateMetadata(CurrentUser actor, UUID itemId,
                                          ItemMetadataRequest request, HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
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
                request.guideImageId() == null ? current.guideImageId() : request.guideImageId());
        audit.record(actor, "MASTER_ITEM_METADATA_UPDATED", "MASTER_ITEM_VERSION",
                current.id(), null, updated, null, http);
        return metadataFrom(updated, sortOrder);
    }

    @Transactional(readOnly = true)
    public ItemConfigDto config(UUID itemId, UUID versionId) {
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
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        ItemRow source = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        String stableCode = duplicateCode(source.stableCode());
        ItemDetailDto detail = content.duplicateItem(itemId, stableCode);
        Map<String, Object> after = new LinkedHashMap<>();
        after.put("newItemId", detail.item().id().toString());
        after.put("stableCode", stableCode);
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
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        requireDraft(itemId, versionId);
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
        itemConfig.replaceEvidenceRules(versionId.toString(), rules);
        audit.record(actor, "MASTER_ITEM_EVIDENCE_RULES_UPDATED", "MASTER_ITEM_VERSION",
                versionId.toString(), null, rules, null, http);
        return itemConfig.evidenceRules(versionId.toString());
    }

    @Transactional
    public List<IssueFieldDto> replaceIssueFields(CurrentUser actor, UUID itemId,
                                                 UUID versionId, List<IssueFieldDto> fields,
                                                 HttpServletRequest http) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        requireDraft(itemId, versionId);
        ConfigValidators.validateIssueFields(fields, optionSets.optionSetCodes());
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
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        requireDraft(itemId, versionId);
        ConfigValidators.validateMeasurementBands(bands);
        itemConfig.replaceMeasurementBands(versionId.toString(), bands);
        audit.record(actor, "MASTER_ITEM_MEASUREMENT_BANDS_UPDATED", "MASTER_ITEM_VERSION",
                versionId.toString(), null, bands, null, http);
        return itemConfig.measurementBands(versionId.toString());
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
                fieldTranslations, source, translatedAr);
    }

    private static String first(String value, String fallback) {
        return value == null || value.isBlank() ? fallback : value;
    }

    @SuppressWarnings("unused")
    private static Map<String, Object> empty() {
        return Map.of();
    }
}

