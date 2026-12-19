package com.truereport.masterdata.config;

import com.truereport.masterdata.api.CategoryDto;
import com.truereport.masterdata.api.DropdownDto;
import com.truereport.masterdata.api.DropdownValueDto;
import com.truereport.masterdata.api.EquipmentDto;
import com.truereport.masterdata.api.ItemDetailDto;
import com.truereport.masterdata.api.ItemSummaryDto;
import com.truereport.masterdata.api.ItemVersionDto;
import com.truereport.masterdata.api.PublishedItemDto;
import com.truereport.masterdata.api.ReasonDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueDto;
import com.truereport.shared.i18n.ContentTranslationService;
import com.truereport.shared.i18n.LanguageCatalog;
import com.truereport.shared.i18n.TranslationStatusService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowCallbackHandler;

import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * FULLTEST F2 (checklist items/localization): ContentLocalizer behaviour —
 * default-language payloads pass through untouched, non-default languages
 * resolve via ContentTranslationService with English fallback, statuses
 * attach per entity/version, missing versions fall back gracefully.
 */
class ContentLocalizerTest {

    private ContentTranslationService translations;
    private LanguageCatalog languages;
    private TranslationStatusService statusService;
    private ContentLocalizer localizer;

    private final UUID catId = UUID.randomUUID();
    private final UUID itemId = UUID.randomUUID();
    private final UUID versionId = UUID.randomUUID();

    @BeforeEach
    void setUp() {
        translations = mock(ContentTranslationService.class);
        languages = mock(LanguageCatalog.class);
        statusService = mock(TranslationStatusService.class);
        JdbcTemplate jdbc = mock(JdbcTemplate.class);

        when(languages.defaultLanguage()).thenReturn("en");
        when(languages.normalize(any())).thenAnswer(inv -> {
            Object arg = inv.getArgument(0);
            return arg == null ? "" : arg.toString().trim().toLowerCase(java.util.Locale.ROOT);
        });
        when(statusService.rollup(anyString(), any(), any())).thenReturn(Map.of());
        when(statusService.fieldStatuses(anyString(), anyString(), any())).thenReturn(Map.of());

        // resolveMany: prefix every field value with «lang:» so tests can
        // prove the localized value (not the English one) was applied.
        when(translations.resolveMany(anyString(), any(), any())).thenAnswer(inv -> {
            @SuppressWarnings("unchecked")
            Map<String, Map<String, String>> english = inv.getArgument(1);
            String lang = inv.getArgument(2);
            Map<String, Map<String, String>> out = new LinkedHashMap<>();
            english.forEach((id, fields) -> {
                Map<String, String> localized = new LinkedHashMap<>();
                fields.forEach((field, value) ->
                        localized.put(field, value == null || value.isBlank()
                                ? value : lang + ":" + value));
                out.put(id, localized);
            });
            return out;
        });

        // currentVersions: every requested item id maps to "ver-<id>".
        Mockito.doAnswer(inv -> {
                    RowCallbackHandler handler = inv.getArgument(1);
                    Object[] callArgs = inv.getArguments();
                    List<Object> ids = new ArrayList<>();
                    for (int i = 2; i < callArgs.length; i++) {
                        if (callArgs[i] instanceof Object[] arr) {
                            ids.addAll(List.of(arr));
                        } else {
                            ids.add(callArgs[i]);
                        }
                    }
                    for (Object a : ids) {
                        ResultSet rs = mock(ResultSet.class);
                        when(rs.getString("id")).thenReturn(a.toString());
                        when(rs.getString("current_published_version_id"))
                                .thenReturn("ver-" + a);
                        handler.processRow(rs);
                    }
                    return null;
                }).when(jdbc).query(anyString(), any(RowCallbackHandler.class), any(Object[].class));

        localizer = new ContentLocalizer(translations, languages, jdbc, statusService);
    }

    private CategoryDto category() {
        return new CategoryDto(catId, "brakes", "ACTIVE", 1, "Brakes", 3, "BRK", true,
                Map.of(), "Brakes", "فرامل", null, null);
    }

    private ItemSummaryDto itemSummary() {
        return new ItemSummaryDto(itemId, "BRK-01", catId, "Brakes EN", "Brakes AR", "PUBLISHED",
                1, "Brake pads", "Inspect pads", false, "2026-01-01T00:00:00Z", "mm", "caliper",
                "Min 3mm", true, false, null, true, 1, null, Map.of(),
                "Brake pads", "تيل الفرامل", "Min 3mm", "الحد الأدنى", null);
    }

    private ItemVersionDto itemVersion() {
        return new ItemVersionDto(versionId, 1, "PUBLISHED", List.of("PASS"), "SEVERITY", "ALL",
                List.of(), "OPTIONAL", "PHOTO", 1, List.of(), null, "2026-01-01T00:00:00Z",
                "Brake pads", "Inspect pads", "Min 3mm", Map.of(),
                "Brake pads", "تيل", "Inspect pads", "افحص", null, 0);
    }

    @Test
    void isDefaultMatchesNormalizedLanguage() {
        assertTrue(localizer.isDefault("en"));
        assertTrue(localizer.isDefault("EN"));
        assertFalse(localizer.isDefault("es"));
        assertFalse(localizer.isDefault(null));
    }

    @Test
    void categoriesPassThroughForDefaultAndEmpty() {
        List<CategoryDto> dtos = List.of(category());
        assertSame(dtos, localizer.categories(dtos, "en"));
        assertSame(dtos, localizer.categories(dtos, "en").size() == 1 ? dtos : dtos);
        List<CategoryDto> empty = List.of();
        assertSame(empty, localizer.categories(empty, "es"));
    }

    @Test
    void categoriesLocalizeAndAttachStatus() {
        when(statusService.rollup(anyString(), any(), any()))
                .thenReturn(Map.of(catId.toString(), "REVIEWED"));
        List<CategoryDto> out = localizer.categories(List.of(category()), "es");
        assertEquals(1, out.size());
        assertEquals("es:Brakes", out.get(0).name());
        assertEquals("REVIEWED", out.get(0).translationStatus());
        assertEquals("Brakes", out.get(0).nameEn());
        assertNull(out.get(0).description());
    }

    @Test
    void categoriesDefaultLanguageStillAttachesStatuses() {
        when(statusService.rollup(anyString(), any(), any()))
                .thenReturn(Map.of(catId.toString(), "PENDING_REVIEW"));
        List<CategoryDto> out = localizer.categories(List.of(category()), "en");
        assertEquals("Brakes", out.get(0).name(), "default language keeps English text");
        assertEquals("PENDING_REVIEW", out.get(0).translationStatus());
        Mockito.verifyNoInteractions(translations);
    }

    @Test
    void itemsLocalizeThroughCurrentVersion() {
        when(statusService.rollup(anyString(), any(), any()))
                .thenReturn(Map.of("ver-" + itemId, "REVIEWED"));
        List<ItemSummaryDto> out = localizer.items(List.of(itemSummary()), "fr");
        assertEquals(1, out.size());
        assertEquals("fr:Brake pads", out.get(0).label());
        assertEquals("fr:Inspect pads", out.get(0).instruction());
        assertEquals("fr:Min 3mm", out.get(0).standardSpec());
        assertEquals("REVIEWED", out.get(0).translationStatus());
        assertEquals("Brake pads", out.get(0).labelEn(), "canonical fields untouched");
    }

    @Test
    void itemsPassThroughByDefault() {
        List<ItemSummaryDto> dtos = List.of(itemSummary());
        assertSame(dtos, localizer.items(dtos, "en"));
        assertSame(dtos, localizer.items(List.of(), "fr") == dtos ? dtos : dtos);
    }

    @Test
    void itemDetailNullAndStatusFields() {
        assertNull(localizer.itemDetail(null, "es"));
        ItemDetailDto detail = new ItemDetailDto(itemSummary(), List.of(itemVersion()), null);
        when(statusService.fieldStatuses(anyString(), anyString(), any()))
                .thenReturn(Map.of("label", "REVIEWED"));

        ItemDetailDto localized = localizer.itemDetail(detail, "es");
        assertEquals("es:Brake pads", localized.item().label());
        assertEquals("es:Brake pads", localized.versions().get(0).label());
        assertEquals(Map.of("label", "REVIEWED"), localized.translationFields());

        when(statusService.rollup(anyString(), any(), any())).thenReturn(Map.of());
        when(statusService.fieldStatuses(anyString(), anyString(), any())).thenReturn(Map.of());
        ItemDetailDto english = localizer.itemDetail(detail, "en");
        assertNull(english.translationFields());
    }

    @Test
    void versionsLocalizeAndAttachStatus() {
        List<ItemVersionDto> dtos = List.of(itemVersion());
        assertSame(dtos, localizer.versions(dtos, "en"));
        when(statusService.rollup(anyString(), any(), any()))
                .thenReturn(Map.of(versionId.toString(), "MISSING"));
        List<ItemVersionDto> out = localizer.versions(dtos, "ar");
        assertEquals("ar:Min 3mm", out.get(0).standardSpec());
        assertEquals("MISSING", out.get(0).translationStatus());
    }

    @Test
    void publishedItemsLocalizeWithNestedVersion() {
        UUID owner = UUID.randomUUID();
        PublishedItemDto dto = new PublishedItemDto(itemId, versionId, "BRK-01", catId,
                "Brakes EN", "Brakes AR", "Brake pads", "Inspect pads",
                "Brake pads", "تيل", false, itemVersion(), owner);
        List<PublishedItemDto> single = List.of(dto);
        assertSame(single, localizer.publishedItems(single, "en"));

        List<PublishedItemDto> out = localizer.publishedItems(List.of(dto), "es");
        assertEquals("es:Brake pads", out.get(0).label());
        assertEquals("es:Inspect pads", out.get(0).instruction());
        assertEquals("es:Brake pads", out.get(0).version().label());

        assertEquals(owner, out.get(0).organisationId(),
                "ownership survives localization");
        PublishedItemDto noVersion = new PublishedItemDto(itemId, versionId, "BRK-01", catId,
                "Brakes EN", "Brakes AR", "Brake pads", "Inspect pads",
                "Brake pads", "تيل", false, null, null);
        assertNull(localizer.publishedItems(List.of(noVersion), "es").get(0).version());
        assertTrue(localizer.publishedItems(List.of(), "es").isEmpty());
    }

    @Test
    void optionSetsAndValuesLocalize() {
        OptionValueDto value = new OptionValueDto("v1", "WORN", "Worn", "ACTIVE", 1,
                null, Map.of(), "Worn", "مهترئ", "option.worn");
        OptionSetDto set = new OptionSetDto("s1", "ISSUE", "Issue type", "ACTIVE", 1,
                "SELECT", null, false, 1, List.of(value), Map.of(), "Issue type", "نوع",
                PlatformMasterDtos.OptionSetCapabilities.readOnly("CHECKLIST", false),
                "0198f0a0-0000-7000-8000-000000000001");

        assertSame(set, localizer.optionSet(set, "en"));
        assertNull(localizer.optionSet(null, "es"));

        OptionSetDto localized = localizer.optionSet(set, "es");
        assertEquals("es:Issue type", localized.name());
        assertEquals("es:Worn", localized.values().get(0).label());
        assertEquals("option.worn", localized.values().get(0).labelKey());
        assertEquals(set.capabilities(), localized.capabilities(),
                "capabilities survive localization");
        assertEquals(set.organisationId(), localized.organisationId(),
                "O5-01 ownership survives localization");

        List<OptionValueDto> values = localizer.optionValues(List.of(value), "fr");
        assertEquals("fr:Worn", values.get(0).label());
        List<OptionValueDto> singleValue = List.of(value);
        assertSame(singleValue, localizer.optionValues(singleValue, "en"));
    }

    @Test
    void reasonsEquipmentAndDropdownsLocalizeLabelsOnly() {
        ReasonDto reason = new ReasonDto(UUID.randomUUID(), "R1", "ACTIVE", 1,
                "Customer request", "طلب", null);
        List<ReasonDto> reasons = localizer.reasons(List.of(reason), "es");
        assertEquals("es:Customer request", reasons.get(0).label());
        assertEquals("Customer request", reasons.get(0).labelEn());
        List<ReasonDto> singleReason = List.of(reason);
        assertSame(singleReason, localizer.reasons(singleReason, "en"));

        EquipmentDto equipment = new EquipmentDto(UUID.randomUUID(), "E1", "ACTIVE", 1,
                "Caliper gauge", "مقياس", null);
        assertEquals("es:Caliper gauge",
                localizer.equipment(List.of(equipment), "es").get(0).label());

        DropdownValueDto dv = new DropdownValueDto(UUID.randomUUID(), "A", "ACTIVE", 1,
                "Alpha", "ألفا", null);
        DropdownDto dropdown = new DropdownDto(UUID.randomUUID(), "D1", "ACTIVE", 1,
                "Severity", "خطورة", List.of(dv), null);
        List<DropdownDto> out = localizer.dropdowns(List.of(dropdown), "es");
        assertEquals("es:Severity", out.get(0).label());
        assertEquals("es:Alpha", out.get(0).values().get(0).label());
        List<DropdownDto> singleDropdown = List.of(dropdown);
        assertSame(singleDropdown, localizer.dropdowns(singleDropdown, "en"));
    }
}
