package com.truereport.masterdata;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.masterdata.api.CatalogItemRequest;
import com.truereport.masterdata.api.CategoryDto;
import com.truereport.masterdata.api.CategoryRequest;
import com.truereport.masterdata.api.CategoryVersionDto;
import com.truereport.masterdata.api.DropdownDto;
import com.truereport.masterdata.api.DropdownValueDto;
import com.truereport.masterdata.api.EquipmentDto;
import com.truereport.masterdata.api.GuideImageDto;
import com.truereport.masterdata.api.ItemCreateRequest;
import com.truereport.masterdata.api.ItemDetailDto;
import com.truereport.masterdata.api.ItemSummaryDto;
import com.truereport.masterdata.api.ItemVersionDto;
import com.truereport.masterdata.api.PublishedItemDto;
import com.truereport.masterdata.api.ReasonDto;
import com.truereport.masterdata.api.RulesRequest;
import com.truereport.masterdata.api.TranslationRequest;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationFieldRegistry;
import com.truereport.masterdata.config.PlatformMasterDtos.IssueFieldDto;
import com.truereport.masterdata.config.ContentLocalizer;
import com.truereport.masterdata.config.ItemConfigRepository;
import com.truereport.masterdata.config.MasterContentOwnership;
import com.truereport.masterdata.config.PlatformContentStore;
import com.truereport.masterdata.config.PlatformContentStore.CategoryRow;
import com.truereport.masterdata.config.PlatformContentStore.CategoryVersionRow;
import com.truereport.masterdata.config.PlatformContentStore.GuideImageRow;
import com.truereport.masterdata.config.PlatformContentStore.ItemRow;
import com.truereport.masterdata.config.PlatformContentStore.VersionRow;
import com.truereport.masterdata.config.PlatformItemService;
import com.truereport.localization.TranslationGate;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.shared.uuid.UuidV7;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.math.BigDecimal;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Service
public class MasterContentService {

    private static final String REASON = "REASON";
    private static final String EQUIPMENT = "EQUIPMENT";
    private static final String DROPDOWN = "DROPDOWN";
    private static final String DROPDOWN_VALUE = "DROPDOWN_VALUE";
    private static final Set<String> RESULT_OPTIONS = Set.of(
            "NO_ISSUE_OBSERVED", "ATTENTION_RECOMMENDED", "DEFECT_FOUND",
            "NOT_CHECKED", "NOT_APPLICABLE", "COULD_NOT_VERIFY");
    private static final Set<String> NOTE_REQUIREMENTS = Set.of("NONE", "OPTIONAL", "REQUIRED");
    private static final Set<String> EVIDENCE_REQUIREMENTS = Set.of(
            "NONE", "OPTIONAL", "REQUIRED", "REQUIRED_MIN_N");
    private static final long MAX_GUIDE_IMAGE_BYTES = 5L * 1024 * 1024;

    private final PlatformContentStore content;
    private final LocalizedContentRepository localized;
    private final PlatformReasonRepository reasons;
    private final PlatformEquipmentRepository equipment;
    private final PlatformDropdownRepository dropdowns;
    private final PlatformDropdownValueRepository dropdownValues;
    private final ObjectStorage objectStorage;
    private final ObjectMapper objectMapper;
    private final ItemConfigRepository itemConfig;
    private final PlatformItemService platformItemService;
    private final FieldAuditService auditService;
    private final TranslationGate translationGate;
    private final DynamicContentTranslations translations;
    private final ContentLocalizer localizer;
    private final com.truereport.shared.i18n.RequestLanguageContext languageContext;
    private final com.truereport.shared.i18n.ContentAuthoring authoring;

    public MasterContentService(PlatformContentStore content,
                                LocalizedContentRepository localized,
                                PlatformReasonRepository reasons,
                                PlatformEquipmentRepository equipment,
                                PlatformDropdownRepository dropdowns,
                                PlatformDropdownValueRepository dropdownValues,
                                ObjectStorage objectStorage,
                                ObjectMapper objectMapper,
                                ItemConfigRepository itemConfig,
                                PlatformItemService platformItemService,
                                FieldAuditService auditService,
                                TranslationGate translationGate,
                                DynamicContentTranslations translations,
                                ContentLocalizer localizer,
                                com.truereport.shared.i18n.RequestLanguageContext languageContext,
                                com.truereport.shared.i18n.ContentAuthoring authoring) {
        this.content = content;
        this.localized = localized;
        this.reasons = reasons;
        this.equipment = equipment;
        this.dropdowns = dropdowns;
        this.dropdownValues = dropdownValues;
        this.objectStorage = objectStorage;
        this.objectMapper = objectMapper;
        this.itemConfig = itemConfig;
        this.platformItemService = platformItemService;
        this.auditService = auditService;
        this.translationGate = translationGate;
        this.translations = translations;
        this.localizer = localizer;
        this.languageContext = languageContext;
        this.authoring = authoring;
    }

    // ---------------------------------------------------------- categories

    @Transactional(readOnly = true)
    public List<CategoryDto> listCategories() {
        return listCategories(null, null);
    }

    @Transactional(readOnly = true)
    public List<CategoryDto> listCategories(String lang) {
        return listCategories(null, lang);
    }

    /**
     * C6-01: platform callers see every category; a tenant sees global plus
     * its own organisation's (the org comes from the session only).
     */
    @Transactional(readOnly = true)
    public List<CategoryDto> listCategories(CurrentUser actor, String lang) {
        return localizer.categories(content.categories(), language(lang)).stream()
                .filter(category ->
                        MasterContentOwnership.isVisible(category.organisationId(), actor))
                .map(category -> visibleCount(category, actor))
                .toList();
    }

    /** C6-01: a tenant only counts global + its own items; platform counts every row. */
    private CategoryDto visibleCount(CategoryDto category, CurrentUser actor) {
        if (actor == null || actor.organisationId() == null) {
            return category;
        }
        return category.withItemCount(
                content.countVisibleItems(category.id().toString(), actor.organisationId()));
    }

    @Transactional
    public CategoryDto createCategory(CurrentUser actor, CategoryRequest request) {
        UUID owner = MasterContentOwnership.createOwner(actor);
        translationGate.requireNewContentAllowed("Category");
        String code = resolveCode(request);
        String name = firstNonBlank(request.name(), source(request.translations(), "name", resolveLabelEn(request)));
        translations.requireEnglishSource("name", name);
        if (content.categoryByCode(code).isPresent()) {
            throw ApiException.conflict("CATEGORY_EXISTS", "Category slug already exists");
        }
        String status = request.active() == null || request.active() ? "ACTIVE" : "RETIRED";
        if (request.status() != null && request.active() == null) {
            status = request.status();
        }
        boolean wantsActive = "ACTIVE".equals(status);
        // FIX.3/D-FF-05: fold legacy nameAr/labelAr into the translations map
        // so create-time authored text persists as reviewable rows.
        Map<String, Map<String, String>> categoryTranslations = translations.mergeLegacy(
                providedTranslations(request.translations()),
                Map.of("name", firstNonBlank(request.nameAr(), request.labelAr())));
        boolean allLiveProvided = translationGate.translationProvidedForLive(
                categoryTranslations, "name");
        CategoryDto created = content.createCategory(code, name.trim(), categoryTranslations,
                request.sortOrder() == null ? 0 : request.sortOrder(),
                wantsActive && allLiveProvided ? "ACTIVE" : (wantsActive ? "DRAFT" : status),
                owner);
        authoring.publish("CATEGORY", created.id().toString(), Map.of("name", name.trim()));
        audit(actor, "MASTER_CATEGORY_CREATED", "CATEGORY", created.id(), Map.of("code", code));
        return created;
    }

    @Transactional
    public CategoryDto updateCategory(CurrentUser actor, UUID id, CategoryRequest request) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        String status = requestedStatus(request);
        if (status != null && !Set.of("ACTIVE", "DRAFT", "RETIRED").contains(status)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "INVALID_STATUS",
                    "error.status.invalid", "Invalid category status");
        }
        if ("RETIRED".equals(status)) {
            return retireCategory(actor, id);
        }
        boolean wantsActive = "ACTIVE".equals(status);
        // C1-01: edits never mutate the ACTIVE row. They land on the single draft
        // revision; activation is what promotes it after the overlay gate passes.
        CategoryVersionRow draft = content.draftCategoryVersion(id.toString())
                .orElseGet(() -> content.createCategoryDraft(id.toString()));
        String name = request.translations() == null || request.translations().get("name") == null
                ? firstNonBlank(request.name(), resolveLabelEn(request))
                : source(request.translations(), "name", firstNonBlank(request.name(), resolveLabelEn(request)));
        if (name.isBlank()) {
            name = draft.name();
        }
        content.updateCategoryDraft(draft.id(), name, request.sortOrder(),
                translations.mergeLegacy(providedTranslations(request.translations()),
                        Map.of("name", firstNonBlank(request.nameAr(), request.labelAr()))));
        authoring.publish("CATEGORY", draft.id(), Map.of("name", name));
        audit(actor, "MASTER_CATEGORY_DRAFT_UPDATED", "CATEGORY", id,
                Map.of("code", current.code(), "version", String.valueOf(draft.versionNo())));
        if (wantsActive) {
            return activateCategoryDraft(actor, id, UUID.fromString(draft.id()));
        }
        return content.categoryDto(id.toString());
    }

    /** C1-01: admin edit context - active row plus its pending draft revision. */
    @Transactional(readOnly = true)
    public CategoryDto category(UUID id) {
        return category(null, id);
    }

    /** C6-01: cross-tenant category ids answer the same neutral 404. */
    @Transactional(readOnly = true)
    public CategoryDto category(CurrentUser actor, UUID id) {
        CategoryDto category = content.categoryDto(id.toString());
        MasterContentOwnership.requireVisible(category.organisationId(), actor);
        return visibleCount(category, actor);
    }

    @Transactional(readOnly = true)
    public List<CategoryVersionDto> categoryVersions(UUID id) {
        return categoryVersions(null, id);
    }

    @Transactional(readOnly = true)
    public List<CategoryVersionDto> categoryVersions(CurrentUser actor, UUID id) {
        CategoryRow category = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireVisible(category.organisationId(), actor);
        return content.categoryVersions(id.toString()).stream()
                .map(version -> content.categoryVersionDto(version.id())).toList();
    }

    @Transactional
    public CategoryVersionDto createCategoryDraft(CurrentUser actor, UUID id) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        if ("RETIRED".equals(current.status())) {
            throw ApiException.conflict("CATEGORY_RETIRED", "Retired categories cannot be edited");
        }
        CategoryVersionRow draft = content.createCategoryDraft(id.toString());
        audit(actor, "MASTER_CATEGORY_DRAFT_CREATED", "CATEGORY", id,
                Map.of("code", current.code(), "version", String.valueOf(draft.versionNo())));
        return content.categoryVersionDto(draft.id());
    }

    @Transactional
    public CategoryVersionDto updateCategoryDraft(CurrentUser actor, UUID id, UUID versionId,
                                                  CategoryRequest request) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        content.requireCategoryDraft(id.toString(), versionId.toString());
        String name = request.translations() == null || request.translations().get("name") == null
                ? firstNonBlank(request.name(), resolveLabelEn(request))
                : source(request.translations(), "name",
                        firstNonBlank(request.name(), resolveLabelEn(request)));
        if (name.isBlank()) {
            name = content.categoryVersion(versionId.toString()).orElseThrow().name();
        }
        CategoryVersionRow updated = content.updateCategoryDraft(versionId.toString(), name,
                request.sortOrder(),
                translations.mergeLegacy(providedTranslations(request.translations()),
                        Map.of("name", firstNonBlank(request.nameAr(), request.labelAr()))));
        authoring.publish("CATEGORY", updated.id(), Map.of("name", name));
        audit(actor, "MASTER_CATEGORY_DRAFT_UPDATED", "CATEGORY", id,
                Map.of("version", String.valueOf(updated.versionNo())));
        return content.categoryVersionDto(updated.id());
    }

    /**
     * C1-01 activation gate. Keeps the L3-02 overlay requirement but returns a
     * structured 409 whose rows name the exact locale/state and the next action
     * instead of the old dead end (edit applied, activation impossible).
     */
    @Transactional
    public CategoryDto activateCategoryDraft(CurrentUser actor, UUID id, UUID versionId) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        CategoryVersionRow draft = content.requireCategoryDraft(id.toString(), versionId.toString());
        List<com.truereport.shared.i18n.TranslationReviewRequiredException.Issue> blockers =
                translationGate.overlayIssues("CATEGORY", draft.id(),
                                TranslationFieldRegistry.fieldsFor("CATEGORY")).stream()
                        .map(issue -> new com.truereport.shared.i18n.TranslationReviewRequiredException.Issue(
                                issue.entityType(), issue.entityId(), issue.field(), issue.lang(),
                                issue.reason(), issue.covered(), issue.required(),
                                nextAction(issue.field(), issue.lang(), issue.reason())))
                        .toList();
        if (!blockers.isEmpty()) {
            throw new com.truereport.shared.i18n.TranslationReviewRequiredException(blockers);
        }
        content.promoteCategoryDraft(id.toString(), versionId.toString(), actor.userId());
        audit(actor, "MASTER_CATEGORY_ACTIVATED", "CATEGORY", id,
                Map.of("version", String.valueOf(draft.versionNo())));
        return content.categoryDto(id.toString());
    }

    @Transactional
    public void discardCategoryDraft(CurrentUser actor, UUID id, UUID versionId) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        content.discardCategoryDraft(id.toString(), versionId.toString());
        audit(actor, "MASTER_CATEGORY_DRAFT_DISCARDED", "CATEGORY", id,
                Map.of("version", versionId.toString()));
    }

    private static String requestedStatus(CategoryRequest request) {
        if (request.active() != null) {
            return request.active() ? "ACTIVE" : "RETIRED";
        }
        return request.status();
    }

    private static String nextAction(String field, String lang, String reason) {
        String target = (lang == null || lang.isBlank() ? "the live" : lang) + " translation of " + field;
        return switch (reason == null ? "" : reason) {
            case "MISSING" -> "Add the " + target + ", get it reviewed, then activate again";
            case "STALE" -> "Re-author the " + target + " against the new source text, "
                    + "get it reviewed, then activate again";
            default -> "Review and approve the " + target + ", then activate again";
        };
    }

    @Transactional
    public CategoryDto retireCategory(CurrentUser actor, UUID id) {
        CategoryRow category = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, category.organisationId());
        long itemCount = content.countVisibleItems(id.toString(), actor.organisationId());
        if (itemCount > 0) {
            throw ApiException.conflict("CATEGORY_IN_USE",
                    "Category still contains " + itemCount + " item(s); retire or move them first");
        }
        content.retireCategory(id.toString());
        audit(actor, "MASTER_CATEGORY_RETIRED", "CATEGORY", id, Map.of("code", category.code()));
        return content.categoryDto(id.toString());
    }

    @Transactional(readOnly = true)
    public List<CategoryDto> listActiveCategories() {
        return listActiveCategories(null);
    }

    /** C6-01: the workshop picker shows global plus the caller organisation's content. */
    @Transactional(readOnly = true)
    public List<CategoryDto> listActiveCategories(CurrentUser actor) {
        return localizer.categories(content.activeCategories(), languageContext.activeLanguage())
                .stream()
                .filter(category ->
                        MasterContentOwnership.isVisible(category.organisationId(), actor))
                .toList();
    }

    @Transactional
    public List<CategoryDto> reorderCategories(CurrentUser actor, List<String> orderedIds) {
        for (String id : orderedIds == null ? List.<String>of() : orderedIds) {
            CategoryRow category = content.category(id).orElseThrow(ApiException::notFound);
            MasterContentOwnership.requireWrite(actor, category.organisationId());
        }
        if (orderedIds != null && !orderedIds.isEmpty()) {
            content.reorderCategories(orderedIds);
        }
        audit(actor, "MASTER_CATEGORY_REORDERED", "CATEGORY", null,
                Map.of("count", String.valueOf(orderedIds == null ? 0 : orderedIds.size())));
        return content.categories();
    }

    // --------------------------------------------------------------- items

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
        validateRules(new RulesRequest(request.resultOptions(), request.severityPolicy(),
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
    public ItemVersionDto updateTranslation(CurrentUser actor, UUID itemId, UUID versionId,
                                            String locale, TranslationRequest request) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        if (item.organisationId() == null) {
            actor.requirePlatformPermission(PlatformPermission.TRANSLATION_WRITE);
        }
        content.requireDraft(itemId, versionId);
        content.updateTranslation(itemId, versionId, locale, request.label(), request.instruction());
        authoring.publish("ITEM", versionId.toString(),
                fieldMap("label", request.label(), "instruction", request.instruction()));
        audit(actor, "MASTER_TRANSLATION_UPDATED", "MASTER_ITEM_VERSION", versionId,
                Map.of("locale", locale));
        return content.itemVersionDto(versionId.toString());
    }

    @Transactional
    public ItemVersionDto updateRules(CurrentUser actor, UUID itemId, UUID versionId,
                                      RulesRequest request) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        validateRules(request);
        content.updateRules(itemId, versionId, request.resultOptions(), request.severityPolicy(),
                request.applicability(), request.reasonCodes(), request.noteRequirement(),
                request.evidenceRequirement(), request.minPhotos() == null ? 0 : request.minPhotos(),
                request.equipmentIds(), request.guideImageId());
        audit(actor, "MASTER_ITEM_RULES_UPDATED", "MASTER_ITEM_VERSION", versionId, Map.of());
        return content.itemVersionDto(versionId.toString());
    }

    @Transactional
    public ItemVersionDto publish(CurrentUser actor, UUID itemId, UUID versionId) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        VersionRow version = content.requireDraft(itemId, versionId);
        requirePublishedTranslation(version);
        List<String> requiredFields = new java.util.ArrayList<>();
        if (notBlank(version.label())) {
            requiredFields.add("label");
        }
        if (notBlank(version.instruction())) {
            requiredFields.add("instruction");
        }
        if (notBlank(version.standardSpec())) {
            requiredFields.add("standardSpec");
        }
        // FIX.3/D-FF-04: aggregate ITEM + every ISSUE_FIELD blocker into one
        // 409 response instead of failing on the first group per attempt.
        java.util.List<com.truereport.shared.i18n.TranslationReviewRequiredException.Issue> issues =
                new java.util.ArrayList<>(
                        translationGate.overlayIssues("ITEM", versionId.toString(), requiredFields));
        for (IssueFieldDto field : itemConfig.issueFields(versionId.toString())) {
            if (field.id() != null && !field.id().isBlank()) {
                issues.addAll(translationGate.overlayIssues("ISSUE_FIELD", field.id(),
                        TranslationFieldRegistry.fieldsFor("ISSUE_FIELD")));
            }
        }
        if (!issues.isEmpty()) {
            throw new com.truereport.shared.i18n.TranslationReviewRequiredException(issues);
        }
        if (itemConfig.resultOptions(versionId.toString()).isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "RESULT_OPTIONS_REQUIRED",
                    "error.resultOptions.required", "At least one result option is required");
        }
        platformItemService.assertPublishable(itemId, versionId);
        content.publish(itemId, versionId, actor.userId());
        audit(actor, "MASTER_ITEM_PUBLISHED", "MASTER_ITEM", itemId,
                Map.of("version", Integer.toString(version.versionNo())));
        return content.itemVersionDto(versionId.toString());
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

    // ---------------------------------------------------------- catalogues

    @Transactional(readOnly = true)
    public List<ReasonDto> listReasons() {
        List<ReasonDto> dtos = reasons.findAllByOrderBySortOrderAsc().stream().map(reason ->
                new ReasonDto(reason.getId(), reason.getCode(), reason.getStatus(),
                        reason.getSortOrder(), text(REASON, reason.getId(), "en", "label"),
                        "", null)).toList();
        return localizer.reasons(dtos, languageContext.activeLanguage());
    }

    @Transactional
    public ReasonDto createReason(CurrentUser actor, CatalogItemRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        String code = codeOrGenerate(request.code(), "RSN", request.labelEn());
        if (reasons.findByCode(code).isPresent()) {
            throw ApiException.conflict("REASON_EXISTS", "Reason code already exists");
        }
        PlatformReason reason = reasons.save(new PlatformReason(code,
                request.sortOrder() == null ? 0 : request.sortOrder()));
        putText(REASON, reason.getId(), "en", "label", request.labelEn());
        authoring.publish("REASON", reason.getId().toString(),
                fieldMap("label", request.labelEn()));
        audit(actor, "MASTER_REASON_CREATED", "REASON", reason.getId(),
                Map.of("code", reason.getCode()));
        return new ReasonDto(reason.getId(), reason.getCode(), reason.getStatus(),
                reason.getSortOrder(), request.labelEn(), "", null);
    }

    @Transactional(readOnly = true)
    public List<EquipmentDto> listEquipment() {
        List<EquipmentDto> dtos = equipment.findAllByOrderBySortOrderAsc().stream()
                .map(this::equipmentDto).toList();
        return localizer.equipment(dtos, languageContext.activeLanguage());
    }

    @Transactional(readOnly = true)
    public List<EquipmentDto> listEquipmentByIds(Collection<UUID> ids) {
        if (ids == null || ids.isEmpty()) {
            return List.of();
        }
        List<EquipmentDto> dtos = equipment.findAllById(ids).stream()
                .sorted(Comparator.comparingInt(PlatformEquipment::getSortOrder))
                .map(this::equipmentDto)
                .toList();
        return localizer.equipment(dtos, languageContext.activeLanguage());
    }

    @Transactional
    public EquipmentDto createEquipment(CurrentUser actor, CatalogItemRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        String code = codeOrGenerate(request.code(), "EQP", request.labelEn());
        PlatformEquipment item = equipment.save(new PlatformEquipment(code,
                request.sortOrder() == null ? 0 : request.sortOrder()));
        putText(EQUIPMENT, item.getId(), "en", "label", request.labelEn());
        authoring.publish("EQUIPMENT", item.getId().toString(),
                fieldMap("label", request.labelEn()));
        audit(actor, "MASTER_EQUIPMENT_CREATED", "EQUIPMENT", item.getId(),
                Map.of("code", item.getCode()));
        return new EquipmentDto(item.getId(), item.getCode(), item.getStatus(),
                item.getSortOrder(), request.labelEn(), "", null);
    }

    @Transactional(readOnly = true)
    public List<DropdownDto> listDropdowns() {
        List<DropdownDto> dtos = dropdowns.findAllByOrderBySortOrderAsc().stream()
                .map(dropdown -> new DropdownDto(
                        dropdown.getId(), dropdown.getCode(), dropdown.getStatus(),
                        dropdown.getSortOrder(),
                        text(DROPDOWN, dropdown.getId(), "en", "label"), "",
                        dropdownValues.findByDropdownIdOrderBySortOrderAsc(dropdown.getId())
                                .stream()
                                .map(value -> new DropdownValueDto(value.getId(),
                                        value.getCode(), value.getStatus(),
                                        value.getSortOrder(),
                                        text(DROPDOWN_VALUE, value.getId(), "en", "label"),
                                        "", null))
                                .toList(),
                        null))
                .toList();
        return localizer.dropdowns(dtos, languageContext.activeLanguage());
    }

    @Transactional
    public DropdownDto createDropdown(CurrentUser actor, CatalogItemRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        String code = codeOrGenerate(request.code(), "DRP", request.labelEn());
        PlatformDropdown dropdown = dropdowns.save(new PlatformDropdown(code,
                request.sortOrder() == null ? 0 : request.sortOrder()));
        putText(DROPDOWN, dropdown.getId(), "en", "label", request.labelEn());
        authoring.publish("DROPDOWN", dropdown.getId().toString(),
                fieldMap("label", request.labelEn()));
        audit(actor, "MASTER_DROPDOWN_CREATED", "DROPDOWN", dropdown.getId(),
                Map.of("code", dropdown.getCode()));
        return new DropdownDto(dropdown.getId(), dropdown.getCode(), dropdown.getStatus(),
                dropdown.getSortOrder(), request.labelEn(), "", List.of(), null);
    }

    @Transactional
    public DropdownValueDto addDropdownValue(CurrentUser actor, UUID dropdownId,
                                             CatalogItemRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        PlatformDropdown dropdown = dropdowns.findById(dropdownId).orElseThrow(ApiException::notFound);
        String code = codeOrGenerate(request.code(), "VAL", request.labelEn());
        PlatformDropdownValue value = dropdownValues.save(new PlatformDropdownValue(dropdown.getId(),
                code, request.sortOrder() == null ? 0 : request.sortOrder()));
        putText(DROPDOWN_VALUE, value.getId(), "en", "label", request.labelEn());
        authoring.publish("DROPDOWN_VALUE", value.getId().toString(),
                fieldMap("label", request.labelEn()));
        audit(actor, "MASTER_DROPDOWN_VALUE_CREATED", "DROPDOWN_VALUE", value.getId(),
                Map.of("dropdownCode", dropdown.getCode(), "code", value.getCode()));
        return new DropdownValueDto(value.getId(), value.getCode(), value.getStatus(),
                value.getSortOrder(), request.labelEn(), "", null);
    }

    // -------------------------------------------------------- guide images

    @Transactional(readOnly = true)
    public List<GuideImageDto> listGuideImages() {
        return content.guideImages();
    }

    @Transactional
    public GuideImageDto uploadGuideImage(CurrentUser actor, MultipartFile file, String altEn,
                                          String licenceNote) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        if (file == null || file.isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "FILE_REQUIRED",
                    "error.file.required", "A guide image file is required");
        }
        if (file.getSize() > MAX_GUIDE_IMAGE_BYTES) {
            throw new ApiException(HttpStatus.PAYLOAD_TOO_LARGE, "FILE_TOO_LARGE",
                    "error.file.tooLarge", "Guide image is too large");
        }
        String mime = file.getContentType() == null ? "" : file.getContentType().toLowerCase();
        if (!Set.of("image/png", "image/jpeg", "image/webp").contains(mime)) {
            throw new ApiException(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "FILE_TYPE_INVALID",
                    "error.file.type", "Only PNG, JPEG and WebP guide images are allowed");
        }
        try {
            byte[] bytes = file.getBytes();
            byte[] hash = MessageDigest.getInstance("SHA-256").digest(bytes);
            String key = "guide/" + UuidV7.generate() + "/" + safeFilename(file.getOriginalFilename());
            objectStorage.put(key, bytes, mime);
            GuideImageRow image = content.createGuideImage(key, hash, mime, bytes.length,
                    licenceNote, firstNonBlank(altEn, null),
                    Map.of(),
                    actor.userId());
            audit(actor, "MASTER_GUIDE_IMAGE_UPLOADED", "GUIDE_IMAGE",
                    UUID.fromString(image.id()), Map.of("mime", mime,
                            "bytes", Long.toString(image.bytes())));
            return content.toGuideDto(image);
        } catch (IOException | NoSuchAlgorithmException e) {
            throw new IllegalStateException("Unable to store guide image", e);
        }
    }

    @Transactional
    public GuideImageDto retireGuideImage(CurrentUser actor, UUID id) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        GuideImageRow image = content.guideImage(id.toString()).orElseThrow(ApiException::notFound);
        content.retireGuideImage(id.toString());
        audit(actor, "MASTER_GUIDE_IMAGE_RETIRED", "GUIDE_IMAGE", id, Map.of());
        return content.toGuideDto(new GuideImageRow(image.id(), image.storageKey(),
                image.contentHash(), image.mime(), image.bytes(), "RETIRED", image.licenceNote(),
                image.alt(), image.uploadedBy(), image.createdAt()));
    }

    @Transactional(readOnly = true)
    public GuideImageContent guideImageContent(UUID id) {
        GuideImageRow image = content.guideImage(id.toString()).orElseThrow(ApiException::notFound);
        return new GuideImageContent(image.mime(), objectStorage.get(image.storageKey()));
    }

    // ------------------------------------------------------------ helpers

    private void validateRules(RulesRequest request) {
        List<String> resultOptions = request.resultOptions() == null ? List.of() : request.resultOptions();
        for (String option : resultOptions) {
            if (!RESULT_OPTIONS.contains(option)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "RESULT_OPTION_INVALID",
                        "error.resultOption.invalid", "Invalid result option");
            }
        }
        String note = request.noteRequirement() == null ? "OPTIONAL" : request.noteRequirement();
        String evidence = request.evidenceRequirement() == null ? "NONE" : request.evidenceRequirement();
        if (!NOTE_REQUIREMENTS.contains(note) || !EVIDENCE_REQUIREMENTS.contains(evidence)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "RULE_INVALID",
                    "error.rule.invalid", "Invalid note or evidence requirement");
        }
        for (String code : request.reasonCodes() == null ? List.<String>of() : request.reasonCodes()) {
            if (reasons.findByCode(code).isEmpty()) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "REASON_NOT_FOUND",
                        "error.reason.notFound", "Unknown reason code");
            }
        }
        for (UUID equipmentId : request.equipmentIds() == null
                ? List.<UUID>of() : request.equipmentIds()) {
            if (!equipment.existsById(equipmentId)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "EQUIPMENT_NOT_FOUND",
                        "error.equipment.notFound", "Unknown equipment");
            }
        }
        if (request.guideImageId() != null
                && content.guideImage(request.guideImageId().toString()).isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "GUIDE_IMAGE_NOT_FOUND",
                    "error.guideImage.notFound", "Unknown guide image");
        }
    }

    private void requirePublishedTranslation(VersionRow version) {
        if (!notBlank(version.label()) || !notBlank(version.instruction())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TRANSLATION_REQUIRED",
                    "error.translation.required",
                    "The source-language label and instruction are required");
        }
    }

    private static Map<String, Map<String, String>> providedTranslations(
            Map<String, Map<String, String>> provided) {
        return provided == null ? Map.of() : provided;
    }

    private String source(Map<String, Map<String, String>> provided, String field, String fallback) {
        String translated = translations.source(provided, field, null);
        return firstNonBlank(translated, fallback);
    }

    private static String firstNonBlank(String preferred, String fallback) {
        if (preferred != null && !preferred.isBlank()) {
            return preferred.trim();
        }
        return fallback == null ? "" : fallback.trim();
    }

    private static boolean notBlank(String value) {
        return value != null && !value.isBlank();
    }

    private static String codeOrGenerate(String code, String prefix, String label) {
        return notBlank(code) ? code.trim() : GeneratedMasterCodes.generate(prefix, label);
    }

    private String resolveCode(CategoryRequest request) {
        // DEC-01: a category code is generated when the caller sends neither a
        // code nor a slug; the name is the only business input required.
        String value = notBlank(request.code()) ? request.code()
                : notBlank(request.slug()) ? request.slug()
                : GeneratedMasterCodes.generate("CAT",
                        firstNonBlank(firstNonBlank(request.nameEn(), request.labelEn()), request.name()));
        return value.trim();
    }

    private String resolveLabelEn(CategoryRequest request) {
        String value = notBlank(request.nameEn()) ? request.nameEn() : request.labelEn();
        return value == null ? "" : value.trim();
    }

    private void requireBilingual(String field, String en, String ar) {
        List<com.truereport.shared.error.FieldIssue> issues = new java.util.ArrayList<>();
        if (!notBlank(en)) {
            issues.add(com.truereport.shared.error.FieldIssue.of(
                    field + "En", "TRANSLATION_REQUIRED", "error.translation.required"));
        }
        if (!issues.isEmpty()) {
            throw ApiException.validation("TRANSLATION_REQUIRED",
                    "An English value is required", issues);
        }
    }

    private void putText(String entityType, UUID entityId, String locale, String field, String value) {
        // M2-03: taxonomy rows live in platform_* tables now, but their text is
        // still written to the legacy localized_content store until M4.
        String safe = value == null ? "" : value;
        LocalizedContent existing = localized
                .findByEntityTypeAndEntityIdAndLocaleAndFieldKey(entityType, entityId, locale, field)
                .orElse(null);
        if (existing == null) {
            localized.save(new LocalizedContent(entityType, entityId, locale, field, safe));
        } else {
            existing.setTextValue(safe);
            localized.save(existing);
        }
    }

    private String text(String entityType, UUID entityId, String locale, String field) {
        return localized
                .findByEntityTypeAndEntityIdAndLocaleAndFieldKey(entityType, entityId, locale, field)
                .map(LocalizedContent::getTextValue).orElse("");
    }

    private EquipmentDto equipmentDto(PlatformEquipment item) {
        return new EquipmentDto(item.getId(), item.getCode(), item.getStatus(), item.getSortOrder(),
                text(EQUIPMENT, item.getId(), "en", "label"),
                "", null);
    }

    private String safeFilename(String filename) {
        String name = filename == null ? "image" : filename.replaceAll("[^A-Za-z0-9._-]", "_");
        return name.isBlank() ? "image" : name;
    }

    private void audit(CurrentUser actor, String action, String entityType, UUID entityId,
                       Map<String, String> metadata) {
        auditService.record(actor, action, entityType,
                entityId == null ? null : entityId.toString(), null, metadata, null, null);
    }

    private static Map<String, String> fieldMap(String... pairs) {
        Map<String, String> fields = new LinkedHashMap<>();
        for (int index = 0; index + 1 < pairs.length; index += 2) {
            String value = pairs[index + 1];
            if (value != null && !value.isBlank()) {
                fields.put(pairs[index], value);
            }
        }
        return fields;
    }

    public record GuideImageContent(String mime, byte[] bytes) {
    }
}


