package com.truereport.masterdata;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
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
import com.truereport.masterdata.config.ContentLocalizer;
import com.truereport.masterdata.config.ItemConfigRepository;
import com.truereport.masterdata.config.PlatformContentStore;
import com.truereport.masterdata.config.PlatformItemService;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.storage.ObjectStorage;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

/**
 * ARCH-01 (spec C §19): the master-content API facade. The implementation is
 * split into cohesive collaborators - {@link MasterCategoryService},
 * {@link MasterItemService}, {@link MasterItemConfigurationService},
 * {@link MasterPublicationValidationService}, {@link MasterTaxonomyService}
 * and {@link MasterGuideImageService} - while every public method signature
 * here is unchanged for controllers and callers.
 *
 * <p>Transaction boundaries moved with the methods: each collaborator method
 * keeps the exact {@code @Transactional} annotation (and therefore the same
 * REQUIRED propagation) the facade method carried before the split. The facade
 * methods themselves are pure delegation and open no transaction of their
 * own.</p>
 */
@Service
public class MasterContentService {

    private final MasterCategoryService categories;
    private final MasterItemService items;
    private final MasterItemConfigurationService itemConfiguration;
    private final MasterPublicationValidationService publication;
    private final MasterTaxonomyService taxonomy;
    private final MasterGuideImageService guideImages;

    @Autowired
    public MasterContentService(MasterCategoryService categories,
                                MasterItemService items,
                                MasterItemConfigurationService itemConfiguration,
                                MasterPublicationValidationService publication,
                                MasterTaxonomyService taxonomy,
                                MasterGuideImageService guideImages) {
        this.categories = categories;
        this.items = items;
        this.itemConfiguration = itemConfiguration;
        this.publication = publication;
        this.taxonomy = taxonomy;
        this.guideImages = guideImages;
    }

    /**
     * Unit-test/compatibility constructor: wires the collaborators directly
     * over the supplied dependencies so existing tests that instantiate the
     * facade with mocks keep compiling unchanged. Spring uses the
     * {@link Autowired} constructor above with the collaborator beans.
     */
    MasterContentService(PlatformContentStore content,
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
                         RequestLanguageContext languageContext,
                         ContentAuthoring authoring) {
        this.categories = new MasterCategoryService(content, translationGate, translations,
                localizer, languageContext, auditService, authoring);
        this.itemConfiguration = new MasterItemConfigurationService(
                content, reasons, equipment, auditService, authoring);
        this.items = new MasterItemService(content, localizer, languageContext, itemConfig,
                translationGate, translations, authoring, auditService, this.itemConfiguration);
        this.publication = new MasterPublicationValidationService(content, translationGate,
                itemConfig, platformItemService, auditService);
        this.taxonomy = new MasterTaxonomyService(localized, reasons, equipment, dropdowns,
                dropdownValues, localizer, languageContext, authoring, auditService);
        this.guideImages = new MasterGuideImageService(content, objectStorage, auditService);
    }

    public record GuideImageContent(String mime, byte[] bytes) {
    }

    // ---------------------------------------------------------- categories

    public List<CategoryDto> listCategories() {
        return categories.listCategories();
    }

    public List<CategoryDto> listCategories(String lang) {
        return categories.listCategories(lang);
    }

    public List<CategoryDto> listCategories(CurrentUser actor, String lang) {
        return categories.listCategories(actor, lang);
    }

    public CategoryDto createCategory(CurrentUser actor, CategoryRequest request) {
        return categories.createCategory(actor, request);
    }

    public CategoryDto updateCategory(CurrentUser actor, UUID id, CategoryRequest request) {
        return categories.updateCategory(actor, id, request);
    }

    public CategoryDto category(UUID id) {
        return categories.category(id);
    }

    public CategoryDto category(CurrentUser actor, UUID id) {
        return categories.category(actor, id);
    }

    public List<CategoryVersionDto> categoryVersions(UUID id) {
        return categories.categoryVersions(id);
    }

    public List<CategoryVersionDto> categoryVersions(CurrentUser actor, UUID id) {
        return categories.categoryVersions(actor, id);
    }

    public CategoryVersionDto createCategoryDraft(CurrentUser actor, UUID id) {
        return categories.createCategoryDraft(actor, id);
    }

    public CategoryVersionDto updateCategoryDraft(CurrentUser actor, UUID id, UUID versionId,
                                                  CategoryRequest request) {
        return categories.updateCategoryDraft(actor, id, versionId, request);
    }

    public CategoryDto activateCategoryDraft(CurrentUser actor, UUID id, UUID versionId) {
        return categories.activateCategoryDraft(actor, id, versionId);
    }

    public void discardCategoryDraft(CurrentUser actor, UUID id, UUID versionId) {
        categories.discardCategoryDraft(actor, id, versionId);
    }

    public CategoryDto retireCategory(CurrentUser actor, UUID id) {
        return categories.retireCategory(actor, id);
    }

    public List<CategoryDto> listActiveCategories() {
        return categories.listActiveCategories();
    }

    public List<CategoryDto> listActiveCategories(CurrentUser actor) {
        return categories.listActiveCategories(actor);
    }

    public List<CategoryDto> reorderCategories(CurrentUser actor, List<String> orderedIds) {
        return categories.reorderCategories(actor, orderedIds);
    }

    // --------------------------------------------------------------- items

    public List<ItemSummaryDto> listItems(String search, UUID categoryId, String status) {
        return items.listItems(search, categoryId, status);
    }

    public List<ItemSummaryDto> listItems(String search, UUID categoryId, String status,
                                          String lang) {
        return items.listItems(search, categoryId, status, lang);
    }

    public List<ItemSummaryDto> listItems(CurrentUser actor, String search, UUID categoryId,
                                          String status, String lang) {
        return items.listItems(actor, search, categoryId, status, lang);
    }

    public List<PublishedItemDto> listPublishedItems(String search, UUID categoryId) {
        return items.listPublishedItems(search, categoryId);
    }

    public List<PublishedItemDto> listPublishedItems(CurrentUser actor, String search,
                                                     UUID categoryId) {
        return items.listPublishedItems(actor, search, categoryId);
    }

    public PublishedItemDto publishedItem(UUID versionId) {
        return items.publishedItem(versionId);
    }

    public PublishedItemDto publishedItem(CurrentUser actor, UUID versionId) {
        return items.publishedItem(actor, versionId);
    }

    public PublishedItemDto publishedItem(UUID viewerOrganisationId, UUID versionId) {
        return items.publishedItem(viewerOrganisationId, versionId);
    }

    public ItemDetailDto itemDetail(UUID itemId) {
        return items.itemDetail(itemId);
    }

    public ItemDetailDto itemDetail(UUID itemId, String lang) {
        return items.itemDetail(itemId, lang);
    }

    public ItemDetailDto itemDetail(CurrentUser actor, UUID itemId, String lang) {
        return items.itemDetail(actor, itemId, lang);
    }

    public List<ItemVersionDto> listVersions(UUID itemId) {
        return items.listVersions(itemId);
    }

    public List<ItemVersionDto> listVersions(UUID itemId, String lang) {
        return items.listVersions(itemId, lang);
    }

    public List<ItemVersionDto> listVersions(CurrentUser actor, UUID itemId, String lang) {
        return items.listVersions(actor, itemId, lang);
    }

    public ItemDetailDto createItem(CurrentUser actor, ItemCreateRequest request) {
        return items.createItem(actor, request);
    }

    public ItemDetailDto createDraft(CurrentUser actor, UUID itemId) {
        return items.createDraft(actor, itemId);
    }

    public ItemVersionDto updateTranslation(CurrentUser actor, UUID itemId, UUID versionId,
                                            String locale, TranslationRequest request) {
        return itemConfiguration.updateTranslation(actor, itemId, versionId, locale, request);
    }

    public ItemVersionDto updateRules(CurrentUser actor, UUID itemId, UUID versionId,
                                      RulesRequest request) {
        return itemConfiguration.updateRules(actor, itemId, versionId, request);
    }

    public ItemVersionDto publish(CurrentUser actor, UUID itemId, UUID versionId) {
        return publication.publish(actor, itemId, versionId);
    }

    public ItemSummaryDto retireItem(CurrentUser actor, UUID itemId) {
        return items.retireItem(actor, itemId);
    }

    // ---------------------------------------------------------- catalogues

    public List<ReasonDto> listReasons() {
        return taxonomy.listReasons();
    }

    public ReasonDto createReason(CurrentUser actor, CatalogItemRequest request) {
        return taxonomy.createReason(actor, request);
    }

    public List<EquipmentDto> listEquipment() {
        return taxonomy.listEquipment();
    }

    public List<EquipmentDto> listEquipmentByIds(Collection<UUID> ids) {
        return taxonomy.listEquipmentByIds(ids);
    }

    public EquipmentDto createEquipment(CurrentUser actor, CatalogItemRequest request) {
        return taxonomy.createEquipment(actor, request);
    }

    public List<DropdownDto> listDropdowns() {
        return taxonomy.listDropdowns();
    }

    public DropdownDto createDropdown(CurrentUser actor, CatalogItemRequest request) {
        return taxonomy.createDropdown(actor, request);
    }

    public DropdownValueDto addDropdownValue(CurrentUser actor, UUID dropdownId,
                                             CatalogItemRequest request) {
        return taxonomy.addDropdownValue(actor, dropdownId, request);
    }

    // -------------------------------------------------------- guide images

    public List<GuideImageDto> listGuideImages() {
        return guideImages.listGuideImages();
    }

    public GuideImageDto uploadGuideImage(CurrentUser actor, MultipartFile file, String altEn,
                                          String licenceNote) {
        return guideImages.uploadGuideImage(actor, file, altEn, licenceNote);
    }

    public GuideImageDto retireGuideImage(CurrentUser actor, UUID id) {
        return guideImages.retireGuideImage(actor, id);
    }

    public GuideImageContent guideImageContent(UUID id) {
        return guideImages.guideImageContent(id);
    }
}
