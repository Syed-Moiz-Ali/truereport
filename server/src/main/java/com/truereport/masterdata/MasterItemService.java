package com.truereport.masterdata;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.api.ItemCreateRequest;
import com.truereport.masterdata.api.ItemDetailDto;
import com.truereport.masterdata.api.ItemSummaryDto;
import com.truereport.masterdata.api.ItemVersionDto;
import com.truereport.masterdata.api.PublishedItemDto;
import com.truereport.masterdata.api.RulesRequest;
import com.truereport.masterdata.config.ContentLocalizer;
import com.truereport.masterdata.config.ItemConfigRepository;
import com.truereport.masterdata.config.MasterContentOwnership;
import com.truereport.masterdata.config.PlatformContentStore;
import com.truereport.masterdata.config.PlatformContentStore.CategoryRow;
import com.truereport.masterdata.config.PlatformContentStore.ItemRow;
import com.truereport.masterdata.config.PlatformContentStore.VersionRow;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.security.CurrentUser;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static com.truereport.masterdata.MasterContentSupport.fieldMap;
import static com.truereport.masterdata.MasterContentSupport.firstNonBlank;
import static com.truereport.masterdata.MasterContentSupport.notBlank;
import static com.truereport.masterdata.MasterContentSupport.providedTranslations;

/**
 * ARCH-01 (spec C §19 "ItemVersions"): item and version reads, item creation,
 * draft creation and retirement, extracted verbatim from
 * {@link MasterContentService}.
 */
@Service
public class MasterItemService {

    private final PlatformContentStore content;
    private final ContentLocalizer localizer;
    private final RequestLanguageContext languageContext;
    private final ItemConfigRepository itemConfig;
    private final TranslationGate translationGate;
    private final DynamicContentTranslations translations;
    private final ContentAuthoring authoring;
    private final FieldAuditService auditService;
    private final MasterItemConfigurationService itemConfiguration;

    public MasterItemService(PlatformContentStore content,
                             ContentLocalizer localizer,
                             RequestLanguageContext languageContext,
                             ItemConfigRepository itemConfig,
                             TranslationGate translationGate,
                             DynamicContentTranslations translations,
                             ContentAuthoring authoring,
                             FieldAuditService auditService,
                             MasterItemConfigurationService itemConfiguration) {
        this.content = content;
        this.localizer = localizer;
        this.languageContext = languageContext;
        this.itemConfig = itemConfig;
        this.translationGate = translationGate;
        this.translations = translations;
        this.authoring = authoring;
        this.auditService = auditService;
        this.itemConfiguration = itemConfiguration;
    }

    @Transactional(readOnly = true)
    public List<ItemSummaryDto> listItems(String search, UUID categoryId, String status) {
        return listItems(null, search, categoryId, status, null);
    }

    @Transactional(readOnly = true)
    public List<ItemSummaryDto> listItems(String search, UUID categoryId, String status,
                                          String lang) {
        return listItems(null, search, categoryId, status, lang);
    }

    /** C6-01: platform sees every item; a tenant sees global plus its own organisation's. */
    @Transactional(readOnly = true)
    public List<ItemSummaryDto> listItems(CurrentUser actor, String search, UUID categoryId,
                                          String status, String lang) {
        return localizer.items(content.items(search, categoryId, status), language(lang))
                .stream()
                .filter(item ->
                        MasterContentOwnership.isVisible(item.organisationId(), actor))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<PublishedItemDto> listPublishedItems(String search, UUID categoryId) {
        return listPublishedItems(null, search, categoryId);
    }

    @Transactional(readOnly = true)
    public List<PublishedItemDto> listPublishedItems(CurrentUser actor, String search,
                                                     UUID categoryId) {
        UUID org = actor == null ? null : actor.organisationId();
        return localizer.publishedItems(content.publishedItems(search, categoryId, org),
                languageContext.activeLanguage());
    }

    @Transactional(readOnly = true)
    public PublishedItemDto publishedItem(UUID versionId) {
        return publishedItem((UUID) null, versionId);
    }

    /** C6-01: a tenant cannot resolve another organisation's version id (neutral 404). */
    @Transactional(readOnly = true)
    public PublishedItemDto publishedItem(CurrentUser actor, UUID versionId) {
        return publishedItem(actor == null ? null : actor.organisationId(), versionId);
    }

    /** Org-id form for callers that only carry the resolved tenant (workshop scope). */
    @Transactional(readOnly = true)
    public PublishedItemDto publishedItem(UUID viewerOrganisationId, UUID versionId) {
        PublishedItemDto item = content.publishedItem(versionId, viewerOrganisationId);
        if (item == null) {
            return null;
        }
        return localizer.publishedItems(List.of(item), languageContext.activeLanguage()).get(0);
    }

    @Transactional(readOnly = true)
    public ItemDetailDto itemDetail(UUID itemId) {
        return itemDetail(null, itemId, null);
    }

    @Transactional(readOnly = true)
    public ItemDetailDto itemDetail(UUID itemId, String lang) {
        return itemDetail(null, itemId, lang);
    }

    @Transactional(readOnly = true)
    public ItemDetailDto itemDetail(CurrentUser actor, UUID itemId, String lang) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireVisible(item.organisationId(), actor);
        return localizer.itemDetail(content.itemDetail(itemId), language(lang));
    }

    @Transactional(readOnly = true)
    public List<ItemVersionDto> listVersions(UUID itemId) {
        return listVersions(null, itemId, null);
    }

    @Transactional(readOnly = true)
    public List<ItemVersionDto> listVersions(UUID itemId, String lang) {
        return listVersions(null, itemId, lang);
    }

    @Transactional(readOnly = true)
    public List<ItemVersionDto> listVersions(CurrentUser actor, UUID itemId, String lang) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireVisible(item.organisationId(), actor);
        return localizer.versions(content.listVersions(itemId), language(lang));
    }

    private String language(String lang) {
        return languageContext.resolve(lang);
    }

    @Transactional
    public ItemDetailDto createItem(CurrentUser actor, ItemCreateRequest request) {
        UUID owner = MasterContentOwnership.createOwner(actor);
        translationGate.requireNewContentAllowed("Item");
        CategoryRow category = content.category(request.categoryId().toString())
                .orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                        "CATEGORY_NOT_FOUND", "error.category.notFound", "Category not found"));
        MasterContentOwnership.requireVisible(category.organisationId(), actor);
        if (category.organisationId() != null) {
            MasterContentOwnership.requireWrite(actor, category.organisationId());
        }
        if (!"ACTIVE".equals(category.status())) {
            throw ApiException.conflict("CATEGORY_RETIRED", "Category is retired");
        }
        // DEC-01: the code is generated by the backend when the caller sends none.
        String stableCode = notBlank(request.stableCode())
                ? request.stableCode().trim()
                : GeneratedMasterCodes.generate("ITEM", firstNonBlank(request.label(), request.labelEn()));
        if (content.itemByCode(stableCode).isPresent()) {
            throw ApiException.conflict("ITEM_CODE_EXISTS", "Stable code already exists");
        }
        itemConfiguration.validateRules(new RulesRequest(request.resultOptions(), request.severityPolicy(),
                request.applicability(), request.reasonCodes(), request.noteRequirement(),
                request.evidenceRequirement(), request.minPhotos(), request.equipmentIds(),
                request.guideImageId()));
        String label = firstNonBlank(request.label(), request.labelEn());
        String instruction = firstNonBlank(request.instruction(), request.instructionEn());
        String standardSpec = firstNonBlank(request.standardSpec(), request.standardSpecEn());
        translations.requireEnglishSource("label", label);
        translations.requireEnglishSource("instruction", instruction);
        // FIX.3/D-FF-05: fold legacy *Ar fields into the translations map so
        // create-time authored text persists as reviewable rows.
        Map<String, String> legacyAr = new LinkedHashMap<>();
        if (notBlank(request.labelAr())) {
            legacyAr.put("label", request.labelAr().trim());
        }
        if (notBlank(request.instructionAr())) {
            legacyAr.put("instruction", request.instructionAr().trim());
        }
        if (notBlank(request.standardSpecAr())) {
            legacyAr.put("standardSpec", request.standardSpecAr().trim());
        }
        Map<String, Map<String, String>> itemTranslations =
                translations.mergeLegacy(providedTranslations(request.translations()), legacyAr);
        ItemDetailDto detail = content.createItem(request.categoryId(),
                stableCode, request.sampleData(),
                request.sortOrder() == null ? 0 : request.sortOrder(),
                label, instruction, standardSpec,
                itemTranslations,
                request.measurementUnit(), request.sensorTool(),
                Boolean.TRUE.equals(request.safetyCritical()),
                Boolean.TRUE.equals(request.multiPoint()), request.maxTyreAgeYears(),
                Boolean.TRUE.equals(request.allowFreeTextNote()), request.resultOptions(),
                request.severityPolicy(), request.applicability(), request.reasonCodes(),
                request.noteRequirement(), request.evidenceRequirement(),
                request.minPhotos() == null ? 0 : request.minPhotos(),
                request.equipmentIds(), request.guideImageId(), owner);
        String versionId = detail.versions().stream().findFirst()
                .map(version -> version.id().toString()).orElse(null);
        if (versionId != null) {
            authoring.publish("ITEM", versionId,
                    fieldMap("label", label, "instruction", instruction,
                            "standardSpec", standardSpec));
        }
        audit(actor, "MASTER_ITEM_CREATED", "MASTER_ITEM", detail.item().id(),
                Map.of("stableCode", detail.item().stableCode(),
                        "sampleData", Boolean.toString(detail.item().sampleData())));
        return detail;
    }

    @Transactional
    public ItemDetailDto createDraft(CurrentUser actor, UUID itemId) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        ItemDetailDto detail = content.createDraft(itemId);
        VersionRow draft = content.latestVersion(itemId.toString()).orElseThrow();
        itemConfig.copyVersionConfig(
                content.versions(itemId.toString()).stream()
                        .filter(version -> !version.id().equals(draft.id()))
                        .findFirst().map(VersionRow::id).orElse(draft.id()),
                draft.id());
        authoring.publish("ITEM", draft.id(),
                fieldMap("label", draft.label(), "instruction", draft.instruction(),
                        "standardSpec", draft.standardSpec()));
        audit(actor, "MASTER_ITEM_DRAFT_CREATED", "MASTER_ITEM", itemId,
                Map.of("version", Integer.toString(draft.versionNo())));
        return detail;
    }

    @Transactional
    public ItemSummaryDto retireItem(CurrentUser actor, UUID itemId) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        ItemSummaryDto retired = content.retireItem(itemId);
        audit(actor, "MASTER_ITEM_RETIRED", "MASTER_ITEM", itemId,
                Map.of("stableCode", item.stableCode()));
        return retired;
    }

    private void audit(CurrentUser actor, String action, String entityType, UUID entityId,
                       Map<String, String> metadata) {
        auditService.record(actor, action, entityType,
                entityId == null ? null : entityId.toString(), null, metadata, null, null);
    }
}
