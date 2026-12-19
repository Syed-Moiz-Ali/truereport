package com.truereport.masterdata;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.api.CategoryDto;
import com.truereport.masterdata.api.CategoryRequest;
import com.truereport.masterdata.api.ItemDetailDto;
import com.truereport.masterdata.api.ItemSummaryDto;
import com.truereport.masterdata.config.ContentLocalizer;
import com.truereport.masterdata.config.ItemConfigRepository;
import com.truereport.masterdata.config.OptionSetRepository;
import com.truereport.masterdata.config.PlatformContentStore;
import com.truereport.masterdata.config.PlatformContentStore.CategoryRow;
import com.truereport.masterdata.config.PlatformContentStore.ItemRow;
import com.truereport.masterdata.config.PlatformItemService;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.storage.ObjectStorage;
import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;

/**
 * C6-01: organisation ownership for master content (categories/items).
 *
 * <p>Platform-global rows (organisation_id NULL) stay platform-OWNER only; a
 * tenant sees global + its own organisation's rows (another org's id is a
 * neutral 404) and its OWNER/ADMIN writes only its own. The owning
 * organisation always comes from the session; duplicate-to-customize is the
 * item duplicate endpoint, whose copy lands in the caller's organisation.</p>
 */
class MasterContentTenantOwnershipTest {

    private static final UUID ORG_A = UUID.fromString("0198f0a0-0000-7000-8000-00000000000a");
    private static final UUID ORG_B = UUID.fromString("0198f0a0-0000-7000-8000-00000000000b");
    private static final UUID CATEGORY_A = UUID.fromString("0198f0a0-0000-7000-8000-0000000000a1");
    private static final UUID CATEGORY_B = UUID.fromString("0198f0a0-0000-7000-8000-0000000000b1");
    private static final UUID CATEGORY_GLOBAL =
            UUID.fromString("0198f0a0-0000-7000-8000-000000000001");
    private static final UUID ITEM_GLOBAL = UUID.fromString("0198f0a0-0000-7000-8000-000000000011");
    private static final UUID ITEM_A = UUID.fromString("0198f0a0-0000-7000-8000-0000000000a2");

    private static final CurrentUser PLATFORM_OWNER = new CurrentUser(
            UUID.randomUUID(), "owner@test", "PLATFORM_OWNER", null, null);
    private static final CurrentUser ORG_A_OWNER = orgUser("ORG_OWNER", ORG_A);
    private static final CurrentUser ORG_A_AREA = orgUser("AREA_MANAGER", ORG_A);
    private static final CurrentUser ORG_B_OWNER = orgUser("ORG_OWNER", ORG_B);
    private static final CurrentUser BRANCH_ADMIN = new CurrentUser(
            UUID.randomUUID(), "branch@test", "WORKSHOP_ADMIN", UUID.randomUUID(), null,
            ORG_A, "WORKSHOP", null, Set.of());

    private static CurrentUser orgUser(String role, UUID organisationId) {
        return new CurrentUser(UUID.randomUUID(), role.toLowerCase() + "@test", role, null,
                null, organisationId, "ORG", role, Set.of());
    }

    private PlatformContentStore content;
    private ContentLocalizer localizer;
    private DynamicContentTranslations translations;
    private TranslationGate translationGate;
    private HttpServletRequest http;
    private MasterContentService master;
    private PlatformItemService items;

    @BeforeEach
    void setUp() {
        content = Mockito.mock(PlatformContentStore.class);
        localizer = Mockito.mock(ContentLocalizer.class);
        translations = Mockito.mock(DynamicContentTranslations.class);
        translationGate = Mockito.mock(TranslationGate.class);
        RequestLanguageContext languageContext = Mockito.mock(RequestLanguageContext.class);
        http = Mockito.mock(HttpServletRequest.class);
        Mockito.when(languageContext.activeLanguage()).thenReturn("en");
        Mockito.when(languageContext.resolve(any())).thenReturn("en");
        Mockito.when(localizer.categories(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(localizer.items(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(localizer.publishedItems(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(localizer.itemDetail(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(localizer.versions(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(translations.mergeLegacy(any(), any())).thenReturn(Map.of());
        Mockito.when(translations.source(any(), anyString(), any())).thenReturn(null);
        Mockito.when(translationGate.translationProvidedForLive(any(), anyString()))
                .thenReturn(true);
        master = new MasterContentService(content,
                Mockito.mock(LocalizedContentRepository.class),
                Mockito.mock(PlatformReasonRepository.class),
                Mockito.mock(PlatformEquipmentRepository.class),
                Mockito.mock(PlatformDropdownRepository.class),
                Mockito.mock(PlatformDropdownValueRepository.class),
                Mockito.mock(ObjectStorage.class), new ObjectMapper(),
                Mockito.mock(ItemConfigRepository.class),
                Mockito.mock(PlatformItemService.class),
                Mockito.mock(FieldAuditService.class), translationGate, translations,
                localizer, languageContext, Mockito.mock(ContentAuthoring.class));
        items = new PlatformItemService(content, Mockito.mock(ItemConfigRepository.class),
                Mockito.mock(OptionSetRepository.class),
                Mockito.mock(FieldAuditService.class), translations);
    }

    // ------------------------------------------------------------ visibility

    private static CategoryDto category(String id, UUID owner) {
        return new CategoryDto(UUID.fromString(id), "C-" + id, "ACTIVE", 0, "Category " + id,
                0, "C-" + id, true, Map.of(), "Category " + id, "", null, null, null,
                owner == null ? null : owner.toString());
    }

    private static ItemSummaryDto item(String id, UUID categoryId, UUID owner) {
        return new ItemSummaryDto(UUID.fromString(id), "I-" + id, categoryId, "Category", "",
                "PUBLISHED", 1, "Item " + id, "", false, "", "", "", "", false, false, null,
                false, 0, "", Map.of(), "Item " + id, "", "", "", null,
                owner == null ? null : owner.toString());
    }

    @Test
    void platformSeesEveryScopeAndTenantSeesGlobalPlusOwn() {
        Mockito.when(content.categories()).thenReturn(List.of(
                category(CATEGORY_GLOBAL.toString(), null),
                category(CATEGORY_A.toString(), ORG_A),
                category(CATEGORY_B.toString(), ORG_B)));
        Mockito.when(content.items(isNull(), isNull(), isNull())).thenReturn(List.of(
                item(ITEM_GLOBAL.toString(), CATEGORY_GLOBAL, null),
                item(ITEM_A.toString(), CATEGORY_A, ORG_A)));

        assertEquals(3, master.listCategories(PLATFORM_OWNER, null).size());
        assertEquals(List.of(CATEGORY_GLOBAL.toString(), CATEGORY_A.toString()),
                master.listCategories(ORG_A_OWNER, null).stream().map(c -> c.id().toString())
                        .toList());
        assertEquals(2, master.listItems(PLATFORM_OWNER, null, null, null, null).size());
        assertEquals(1, master.listItems(ORG_B_OWNER, null, null, null, null).size(),
                "another tenant's item is hidden");
    }

    @Test
    void foreignOrganisationContentIsANeutralNotFound() {
        Mockito.when(content.categoryDto(CATEGORY_B.toString()))
                .thenReturn(category(CATEGORY_B.toString(), ORG_B));
        Mockito.when(content.category(CATEGORY_B.toString())).thenReturn(Optional.of(
                new CategoryRow(CATEGORY_B.toString(), "C-B", "Category B", "ACTIVE", 0, ORG_B)));
        Mockito.when(content.item(ITEM_A.toString())).thenReturn(Optional.of(
                new ItemRow(ITEM_A.toString(), "I-A", CATEGORY_A.toString(), "Category A",
                        "PUBLISHED", null, false, 0, ORG_A)));

        assertEquals(404, assertThrows(ApiException.class,
                () -> master.category(ORG_A_OWNER, CATEGORY_B)).status().value());
        assertEquals(404, assertThrows(ApiException.class,
                () -> master.listVersions(ORG_B_OWNER, UUID.fromString(ITEM_A.toString()), null))
                .status().value());
        assertEquals(404, assertThrows(ApiException.class,
                () -> master.itemDetail(ORG_B_OWNER, UUID.fromString(ITEM_A.toString()), null))
                .status().value());
        assertEquals(CATEGORY_B.toString(),
                master.category(PLATFORM_OWNER, CATEGORY_B).id().toString(),
                "platform oversight still reads it");
    }

    // --------------------------------------------------------------- writes

    @Test
    void globalCategoryIsNeverWritableByATenant() {
        Mockito.when(content.category(CATEGORY_GLOBAL.toString())).thenReturn(Optional.of(
                new CategoryRow(CATEGORY_GLOBAL.toString(), "C-G", "Global", "ACTIVE", 0, null)));

        assertEquals(403, assertThrows(ApiException.class,
                () -> master.updateCategory(ORG_A_OWNER, CATEGORY_GLOBAL, renameRequest()))
                .status().value());
        assertEquals(403, assertThrows(ApiException.class,
                () -> master.retireCategory(ORG_A_OWNER, CATEGORY_GLOBAL)).status().value());
        Mockito.verify(content, Mockito.never()).retireCategory(anyString());
    }

    @Test
    void platformCannotWriteTenantContent() {
        Mockito.when(content.category(CATEGORY_A.toString())).thenReturn(Optional.of(
                new CategoryRow(CATEGORY_A.toString(), "C-A", "Tenant A", "ACTIVE", 0, ORG_A)));

        assertEquals(403, assertThrows(ApiException.class,
                () -> master.updateCategory(PLATFORM_OWNER, CATEGORY_A, renameRequest()))
                .status().value(), "platform admins view tenant content but never edit it");
    }

    @Test
    void orgOwnedCreateTakesTheOwnerFromTheSessionOnly() {
        Mockito.when(content.categoryByCode("PAINT")).thenReturn(Optional.empty());
        Mockito.when(content.createCategory(anyString(), anyString(), any(), anyInt(),
                anyString(), eq(ORG_A))).thenReturn(category(CATEGORY_A.toString(), ORG_A));

        CategoryDto created = master.createCategory(ORG_A_OWNER,
                new CategoryRequest("PAINT", "Paint", null, 0, null));

        assertEquals(ORG_A.toString(), created.organisationId());
        Mockito.verify(content).createCategory(anyString(), anyString(), any(), anyInt(),
                anyString(), eq(ORG_A));
        Mockito.verify(content, Mockito.never()).createCategory(anyString(), anyString(), any(),
                anyInt(), anyString(), eq(ORG_B));
    }

    @Test
    void platformCreateStaysGlobalAndAreaManagerCannotCreate() {
        Mockito.when(content.categoryByCode("PAINT")).thenReturn(Optional.empty());
        Mockito.when(content.createCategory(anyString(), anyString(), any(), anyInt(),
                anyString(), isNull())).thenReturn(category(CATEGORY_GLOBAL.toString(), null));

        assertNull(master.createCategory(PLATFORM_OWNER,
                new CategoryRequest("PAINT", "Paint", null, 0, null)).organisationId());
        assertEquals(403, assertThrows(ApiException.class,
                () -> master.createCategory(ORG_A_AREA,
                        new CategoryRequest("PAINT", "Paint", null, 0, null))).status().value());
        assertEquals(403, assertThrows(ApiException.class,
                () -> master.createCategory(BRANCH_ADMIN,
                        new CategoryRequest("PAINT", "Paint", null, 0, null))).status().value());
    }

    // -------------------------------------------- duplicate-to-customize

    @Test
    void duplicateToCustomizeOwnsTheCallerOrganisation() {
        Mockito.when(content.item(ITEM_GLOBAL.toString())).thenReturn(Optional.of(
                new ItemRow(ITEM_GLOBAL.toString(), "GLOBAL_ITEM", CATEGORY_GLOBAL.toString(),
                        "Global", "PUBLISHED", null, false, 0, null)));
        Mockito.when(content.itemByCode(anyString())).thenReturn(Optional.empty());
        Mockito.when(content.duplicateItem(any(), anyString(), any()))
                .thenReturn(new ItemDetailDto(item(ITEM_A.toString(), CATEGORY_A, ORG_A), List.of(), null));

        items.duplicateItem(ORG_A_OWNER, ITEM_GLOBAL, http);

        Mockito.verify(content).duplicateItem(eq(ITEM_GLOBAL), eq("GLOBAL_ITEM_COPY"), eq(ORG_A));
    }

    @Test
    void platformDuplicateStaysGlobalAndCannotCopyTenantContent() {
        Mockito.when(content.item(ITEM_GLOBAL.toString())).thenReturn(Optional.of(
                new ItemRow(ITEM_GLOBAL.toString(), "GLOBAL_ITEM", CATEGORY_GLOBAL.toString(),
                        "Global", "PUBLISHED", null, false, 0, null)));
        Mockito.when(content.itemByCode(anyString())).thenReturn(Optional.empty());
        Mockito.when(content.duplicateItem(any(), anyString(), any()))
                .thenReturn(new ItemDetailDto(item(ITEM_A.toString(), CATEGORY_A, ORG_A), List.of(), null));

        items.duplicateItem(PLATFORM_OWNER, ITEM_GLOBAL, http);

        Mockito.verify(content).duplicateItem(eq(ITEM_GLOBAL), anyString(), isNull());

        Mockito.when(content.item(ITEM_A.toString())).thenReturn(Optional.of(
                new ItemRow(ITEM_A.toString(), "A_ITEM", CATEGORY_A.toString(), "Tenant A",
                        "PUBLISHED", null, false, 0, ORG_A)));
        assertEquals(403, assertThrows(ApiException.class,
                () -> items.duplicateItem(PLATFORM_OWNER, ITEM_A, http)).status().value());
        assertEquals(404, assertThrows(ApiException.class,
                () -> items.duplicateItem(ORG_B_OWNER, ITEM_A, http)).status().value());
    }

    @Test
    void duplicateOfOwnItemStaysInTheSameOrganisation() {
        Mockito.when(content.item(ITEM_A.toString())).thenReturn(Optional.of(
                new ItemRow(ITEM_A.toString(), "A_ITEM", CATEGORY_A.toString(), "Tenant A",
                        "PUBLISHED", null, false, 0, ORG_A)));
        Mockito.when(content.itemByCode(anyString())).thenReturn(Optional.empty());
        Mockito.when(content.duplicateItem(any(), anyString(), any()))
                .thenReturn(new ItemDetailDto(item(ITEM_A.toString(), CATEGORY_A, ORG_A), List.of(), null));

        items.duplicateItem(ORG_A_OWNER, ITEM_A, http);

        Mockito.verify(content).duplicateItem(eq(ITEM_A), anyString(), eq(ORG_A));
    }

    private static CategoryRequest renameRequest() {
        return new CategoryRequest(null, "Renamed", null, null, null, null, null, null, null,
                null, null);
    }
}
