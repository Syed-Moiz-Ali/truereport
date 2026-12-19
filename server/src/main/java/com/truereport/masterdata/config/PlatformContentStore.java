package com.truereport.masterdata.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.masterdata.api.CategoryDto;
import com.truereport.masterdata.api.CategoryVersionDto;
import com.truereport.masterdata.api.GuideImageDto;
import com.truereport.masterdata.api.ItemDetailDto;
import com.truereport.masterdata.api.ItemSummaryDto;
import com.truereport.masterdata.api.ItemVersionDto;
import com.truereport.masterdata.api.PublishedItemDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.uuid.UuidBinaryConverter;
import com.truereport.shared.uuid.UuidV7;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

/**
 * Clean Platform Admin content store. Reads and writes only the neutral
 * source columns of the platform_* tables; every non-default language lives in
 * {@code platform_translations}.
 */
@Repository
public class PlatformContentStore {

    private final JdbcTemplate jdbc;
    private final ObjectMapper objectMapper;
    private final DynamicContentTranslations translations;
    private final ItemConfigRepository itemConfig;

    public PlatformContentStore(JdbcTemplate jdbc, ObjectMapper objectMapper,
                                DynamicContentTranslations translations,
                                ItemConfigRepository itemConfig) {
        this.jdbc = jdbc;
        this.objectMapper = objectMapper;
        this.translations = translations;
        this.itemConfig = itemConfig;
    }

    // ------------------------------------------------------------- records

    public record CategoryRow(String id, String code, String name,
                              String status, int sortOrder, UUID organisationId) {
    }

    /** C1-01 draft revision of a category; overlays live under this id. */
    public record CategoryVersionRow(String id, String categoryId, int versionNo,
                                     String status, String name, int sortOrder,
                                     LocalDateTime publishedAt, String publishedBy) {
    }

    public record ItemRow(String id, String stableCode, String categoryId, String categoryName,
                          String status, String currentPublishedVersionId,
                          boolean sampleData, int sortOrder, UUID organisationId) {
    }

    public record VersionRow(
            String id, String itemId, int versionNo, String status,
            String label, String instruction, String standardSpec,
            String measurementUnit, String sensorTool,
            boolean safetyCritical, boolean multiPoint, Integer maxTyreAgeYears,
            boolean allowFreeTextNote, String resultOptionsJson, String severityPolicyJson,
            String applicabilityJson, String reasonCodesJson, String noteRequirement,
            String evidenceRequirement, int minPhotos, String equipmentIdsJson,
            String guideImageId, LocalDateTime publishedAt, String publishedBy,
            int rowVersion) {
    }

    public record GuideImageRow(String id, String storageKey, byte[] contentHash, String mime,
                                long bytes, String status, String licenceNote, String alt,
                                String uploadedBy, LocalDateTime createdAt) {
    }

    // ---------------------------------------------------------- categories

    private static final RowMapper<CategoryRow> CATEGORY_MAPPER = (rs, i) -> new CategoryRow(
            rs.getString("id"), rs.getString("code"), rs.getString("name"),
            rs.getString("status"), rs.getInt("sort_order"),
            UuidBinaryConverter.fromBytes(rs.getBytes("organisation_id")));

    public List<CategoryDto> categories() {
        Map<String, CategoryVersionRow> drafts = new LinkedHashMap<>();
        for (CategoryVersionRow draft : categoryVersionsByStatus("DRAFT")) {
            drafts.putIfAbsent(draft.categoryId(), draft);
        }
        return jdbc.query("""
                SELECT id, code, name, status, sort_order, organisation_id
                FROM platform_categories ORDER BY sort_order, code
                """, CATEGORY_MAPPER).stream()
                .map(row -> toCategoryDto(row, countItems(row.id()), drafts.get(row.id())))
                .toList();
    }

    public List<CategoryDto> activeCategories() {
        return jdbc.query("""
                SELECT id, code, name, status, sort_order, organisation_id
                FROM platform_categories WHERE status = 'ACTIVE' ORDER BY sort_order, code
                """, CATEGORY_MAPPER).stream()
                .map(row -> toCategoryDto(row, countItems(row.id()), null)).toList();
    }

    public Optional<CategoryRow> category(String id) {
        return jdbc.query("""
                SELECT id, code, name, status, sort_order, organisation_id
                FROM platform_categories WHERE id = ?
                """, CATEGORY_MAPPER, id).stream().findFirst();
    }

    public Optional<CategoryRow> categoryByCode(String code) {
        return jdbc.query("""
                SELECT id, code, name, status, sort_order, organisation_id
                FROM platform_categories WHERE code = ?
                """, CATEGORY_MAPPER, code).stream().findFirst();
    }

    public CategoryDto createCategory(String code, String name,
                                      Map<String, Map<String, String>> fieldTranslations,
                                      int sortOrder, String status, UUID organisationId) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_categories
                    (id, code, name, status, sort_order, organisation_id,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, id, code, name, status, sortOrder,
                UuidBinaryConverter.toBytes(organisationId));
        translations.saveOverlays("CATEGORY", id, fieldTranslations, "APPROVED");
        return toCategoryDto(category(id).orElseThrow(), 0, null);
    }

    public CategoryDto updateCategory(String id, String name,
                                      Map<String, Map<String, String>> fieldTranslations,
                                      Integer sortOrder, String status) {
        CategoryRow current = category(id).orElseThrow(ApiException::notFound);
        jdbc.update("""
                UPDATE platform_categories
                SET name = ?, sort_order = ?, status = ?,
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ?
                """, blankTo(name, current.name()),
                sortOrder == null ? current.sortOrder() : sortOrder,
                status == null ? current.status() : status, id);
        translations.saveOverlays("CATEGORY", id, fieldTranslations, "APPROVED");
        return toCategoryDto(category(id).orElseThrow(), countItems(id),
                draftCategoryVersion(id).orElse(null));
    }

    public void setCategoryStatus(String id, String status) {
        jdbc.update("""
                UPDATE platform_categories SET status = ?, updated_at = CURRENT_TIMESTAMP,
                    version = version + 1 WHERE id = ?
                """, status, id);
    }

    public void retireCategory(String id) {
        discardDraftIfPresent(id);
        jdbc.update("""
                UPDATE platform_category_versions SET status = 'RETIRED',
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE category_id = ? AND status = 'ACTIVE'
                """, id);
        jdbc.update("""
                UPDATE platform_categories SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP,
                    version = version + 1 WHERE id = ?
                """, id);
    }

    private void discardDraftIfPresent(String categoryId) {
        draftCategoryVersion(categoryId).ifPresent(draft -> {
            translations.deleteAll("CATEGORY", draft.id());
            jdbc.update("DELETE FROM platform_category_versions WHERE id = ?", draft.id());
        });
    }

    public void reorderCategories(List<String> orderedIds) {
        int order = 1;
        for (String id : orderedIds) {
            jdbc.update("""
                    UPDATE platform_categories SET sort_order = ?, updated_at = CURRENT_TIMESTAMP
                    WHERE id = ?
                    """, order++, id);
        }
    }

    public long countItems(String categoryId) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_items WHERE category_id = ?", Integer.class, categoryId);
        return count == null ? 0 : count;
    }

    /**
     * C6-01: item count a viewer may see - platform callers (null org) count
     * everything, a tenant counts platform-global items plus its own.
     */
    public long countVisibleItems(String categoryId, UUID viewerOrganisationId) {
        if (viewerOrganisationId == null) {
            return countItems(categoryId);
        }
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_items
                WHERE category_id = ? AND (organisation_id IS NULL OR organisation_id = ?)
                """, Integer.class, categoryId,
                UuidBinaryConverter.toBytes(viewerOrganisationId));
        return count == null ? 0 : count;
    }

    public CategoryDto categoryDto(String id) {
        CategoryRow row = category(id).orElseThrow(ApiException::notFound);
        return toCategoryDto(row, countItems(id), draftCategoryVersion(id).orElse(null));
    }

    public ItemVersionDto itemVersionDto(String versionId) {
        return toVersionDto(version(versionId).orElseThrow(ApiException::notFound));
    }

    public Map<String, Map<String, String>> categoryTranslations(CategoryRow row) {
        return translations.view("CATEGORY", row.id(), Map.of("name", safe(row.name())));
    }

    // -------------------------------------------------- category revisions

    private static final RowMapper<CategoryVersionRow> CATEGORY_VERSION_MAPPER = (rs, i) ->
            new CategoryVersionRow(rs.getString("id"), rs.getString("category_id"),
                    rs.getInt("version_no"), rs.getString("status"), rs.getString("name"),
                    rs.getInt("sort_order"),
                    rs.getObject("published_at", LocalDateTime.class),
                    rs.getString("published_by"));

    private static final String CATEGORY_VERSION_SELECT = """
            SELECT id, category_id, version_no, status, name, sort_order,
                   published_at, published_by
            FROM platform_category_versions
            """;

    public List<CategoryVersionRow> categoryVersions(String categoryId) {
        return jdbc.query(CATEGORY_VERSION_SELECT
                        + " WHERE category_id = ? ORDER BY version_no DESC",
                CATEGORY_VERSION_MAPPER, categoryId);
    }

    public Optional<CategoryVersionRow> categoryVersion(String versionId) {
        return jdbc.query(CATEGORY_VERSION_SELECT + " WHERE id = ?",
                CATEGORY_VERSION_MAPPER, versionId).stream().findFirst();
    }

    public CategoryVersionDto categoryVersionDto(String versionId) {
        return toCategoryVersionDto(categoryVersion(versionId)
                .orElseThrow(ApiException::notFound));
    }

    /** The single editable revision, if one exists (mirrors the item single-draft rule). */
    public Optional<CategoryVersionRow> draftCategoryVersion(String categoryId) {
        return jdbc.query(CATEGORY_VERSION_SELECT
                        + " WHERE category_id = ? AND status = 'DRAFT' ORDER BY version_no DESC",
                CATEGORY_VERSION_MAPPER, categoryId).stream().findFirst();
    }

    public Optional<CategoryVersionRow> activeCategoryVersion(String categoryId) {
        return jdbc.query(CATEGORY_VERSION_SELECT
                        + " WHERE category_id = ? AND status = 'ACTIVE' ORDER BY version_no DESC",
                CATEGORY_VERSION_MAPPER, categoryId).stream().findFirst();
    }

    private List<CategoryVersionRow> categoryVersionsByStatus(String status) {
        return jdbc.query(CATEGORY_VERSION_SELECT
                + " WHERE status = ? ORDER BY category_id, version_no DESC",
                CATEGORY_VERSION_MAPPER, status);
    }

    /**
     * Creates the draft revision of a category, copying the live source text
     * and overlays through the same overlay mechanism the item draft uses.
     * One draft per category: a second create is a 409 conflict.
     */
    public CategoryVersionRow createCategoryDraft(String categoryId) {
        CategoryRow category = category(categoryId).orElseThrow(ApiException::notFound);
        if (draftCategoryVersion(categoryId).isPresent()) {
            throw ApiException.conflict("CATEGORY_DRAFT_EXISTS",
                    "A draft revision already exists; edit or discard it first");
        }
        Integer maxVersion = jdbc.queryForObject("""
                SELECT COALESCE(MAX(version_no), 0) FROM platform_category_versions
                WHERE category_id = ?
                """, Integer.class, categoryId);
        String draftId = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_category_versions
                    (id, category_id, version_no, status, name, sort_order,
                     published_at, published_by, created_at, updated_at, version)
                VALUES (?, ?, ?, 'DRAFT', ?, ?, NULL, NULL,
                        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, draftId, categoryId, (maxVersion == null ? 0 : maxVersion) + 1,
                category.name(), category.sortOrder());
        translations.saveOverlays("CATEGORY", draftId,
                translations.view("CATEGORY", categoryId,
                        Map.of("name", safe(category.name()))), "APPROVED");
        return categoryVersion(draftId).orElseThrow();
    }

    public CategoryVersionRow updateCategoryDraft(String versionId, String name,
                                                  Integer sortOrder,
                                                  Map<String, Map<String, String>> fieldTranslations) {
        CategoryVersionRow draft = requireCategoryDraftById(versionId);
        jdbc.update("""
                UPDATE platform_category_versions
                SET name = ?, sort_order = ?, updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ?
                """, name, sortOrder == null ? draft.sortOrder() : sortOrder, versionId);
        // Q125: a source edit outsources every stored overlay of the field to STALE
        // before the request translations are upserted against the new hash.
        translations.markSourceChanged("CATEGORY", versionId,
                Map.of("name", name == null ? "" : name));
        translations.saveOverlays("CATEGORY", versionId, fieldTranslations, "APPROVED");
        return categoryVersion(versionId).orElseThrow();
    }

    public CategoryVersionRow requireCategoryDraft(String categoryId, String versionId) {
        CategoryVersionRow version = categoryVersion(versionId).orElseThrow(ApiException::notFound);
        if (!version.categoryId().equals(categoryId)) {
            throw ApiException.notFound();
        }
        return requireDraftStatus(version);
    }

    private CategoryVersionRow requireCategoryDraftById(String versionId) {
        return requireDraftStatus(categoryVersion(versionId).orElseThrow(ApiException::notFound));
    }

    private static CategoryVersionRow requireDraftStatus(CategoryVersionRow version) {
        if (!"DRAFT".equals(version.status())) {
            throw ApiException.conflict("VERSION_IMMUTABLE",
                    "Only draft revisions can be changed");
        }
        return version;
    }

    /**
     * Promotes an approved draft into the ACTIVE row: live columns first, then
     * the version history, then the overlay set (so the active read path keeps
     * serving the approved text keyed by the category id).
     */
    public CategoryVersionRow promoteCategoryDraft(String categoryId, String versionId,
                                                   UUID actorId) {
        CategoryVersionRow draft = requireCategoryDraft(categoryId, versionId);
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        jdbc.update("""
                UPDATE platform_categories
                SET name = ?, sort_order = ?, status = 'ACTIVE',
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ?
                """, draft.name(), draft.sortOrder(), categoryId);
        jdbc.update("""
                UPDATE platform_category_versions
                SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE category_id = ? AND status = 'ACTIVE'
                """, categoryId);
        jdbc.update("""
                UPDATE platform_category_versions
                SET status = 'ACTIVE', published_at = ?, published_by = ?,
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ?
                """, now, actorId == null ? null : actorId.toString(), versionId);
        promoteOverlays(versionId, categoryId);
        return categoryVersion(versionId).orElseThrow();
    }

    /** Copies the revision overlay set onto the live category id (upsert per row). */
    private void promoteOverlays(String versionId, String categoryId) {
        List<Map<String, Object>> rows = jdbc.queryForList("""
                SELECT field_name, lang, body, origin, status, source_lang, source_hash,
                       provider, reviewed_by, reviewed_at
                FROM content_translation
                WHERE entity_type = 'CATEGORY' AND entity_id = ?
                """, versionId);
        for (Map<String, Object> row : rows) {
            Object field = row.get("field_name");
            Object lang = row.get("lang");
            int updated = jdbc.update("""
                    UPDATE content_translation
                    SET body = ?, origin = ?, status = ?, source_lang = ?, source_hash = ?,
                        provider = ?, reviewed_by = ?, reviewed_at = ?,
                        updated_at = CURRENT_TIMESTAMP
                    WHERE entity_type = 'CATEGORY' AND entity_id = ?
                      AND field_name = ? AND lang = ?
                    """, row.get("body"), row.get("origin"), row.get("status"),
                    row.get("source_lang"), row.get("source_hash"), row.get("provider"),
                    row.get("reviewed_by"), row.get("reviewed_at"), categoryId, field, lang);
            if (updated == 0) {
                jdbc.update("""
                        INSERT INTO content_translation
                            (id, entity_type, entity_id, field_name, lang, body, origin, status,
                             source_lang, source_hash, provider, reviewed_by, reviewed_at,
                             created_at, updated_at)
                        VALUES (?, 'CATEGORY', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                                CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                        """, UuidV7.generate().toString(), categoryId, field, lang,
                        row.get("body"), row.get("origin"), row.get("status"),
                        row.get("source_lang"), row.get("source_hash"), row.get("provider"),
                        row.get("reviewed_by"), row.get("reviewed_at"));
            }
        }
    }

    public void discardCategoryDraft(String categoryId, String versionId) {
        CategoryVersionRow draft = requireCategoryDraft(categoryId, versionId);
        translations.deleteAll("CATEGORY", draft.id());
        jdbc.update("DELETE FROM platform_category_versions WHERE id = ?", draft.id());
    }

    private CategoryVersionDto toCategoryVersionDto(CategoryVersionRow row) {
        Map<String, Map<String, String>> fieldTranslations = translations.view("CATEGORY",
                row.id(), Map.of("name", safe(row.name())));
        String labelAr = translations.resolve("CATEGORY", row.id(), "name", "ar",
                safe(row.name()));
        return new CategoryVersionDto(UUID.fromString(row.id()),
                UUID.fromString(row.categoryId()), row.versionNo(), row.status(), row.name(),
                row.sortOrder(), fieldTranslations, row.name(), labelAr,
                row.publishedAt() == null ? "" : row.publishedAt().toString(),
                safe(row.publishedBy()));
    }

    private CategoryDto toCategoryDto(CategoryRow row, long itemCount,
                                      CategoryVersionRow draft) {
        Map<String, Map<String, String>> fieldTranslations = categoryTranslations(row);
        String labelAr = translations.resolve("CATEGORY", row.id(), "name", "ar",
                safe(row.name()));
        return new CategoryDto(UUID.fromString(row.id()), row.code(), row.status(), row.sortOrder(),
                row.name(), itemCount, row.code(), "ACTIVE".equals(row.status()),
                fieldTranslations, row.name(), labelAr, null, null,
                draft == null ? null : toCategoryVersionDto(draft),
                row.organisationId() == null ? null : row.organisationId().toString());
    }

    // --------------------------------------------------------------- items

    private static final RowMapper<ItemRow> ITEM_MAPPER = (rs, i) -> new ItemRow(
            rs.getString("id"), rs.getString("stable_code"), rs.getString("category_id"),
            rs.getString("category_name"),
            rs.getString("status"), rs.getString("current_published_version_id"),
            rs.getBoolean("sample_data"), rs.getInt("sort_order"),
            UuidBinaryConverter.fromBytes(rs.getBytes("organisation_id")));

    private static final String ITEM_SELECT = """
            SELECT i.id, i.stable_code, i.category_id, c.name AS category_name,
                   i.status, i.current_published_version_id,
                   i.sample_data, i.sort_order, i.organisation_id
            FROM platform_items i
            JOIN platform_categories c ON c.id = i.category_id
            """;

    public List<ItemRow> items() {
        return jdbc.query(ITEM_SELECT + " ORDER BY i.sort_order, i.stable_code", ITEM_MAPPER);
    }

    public Optional<ItemRow> item(String id) {
        return jdbc.query(ITEM_SELECT + " WHERE i.id = ?", ITEM_MAPPER, id)
                .stream().findFirst();
    }

    public Optional<ItemRow> itemByCode(String stableCode) {
        return jdbc.query(ITEM_SELECT + " WHERE i.stable_code = ?", ITEM_MAPPER, stableCode)
                .stream().findFirst();
    }

    public List<ItemSummaryDto> items(String search, UUID categoryId, String status) {
        String query = search == null ? "" : search.trim().toLowerCase();
        return items().stream()
                .filter(item -> categoryId == null || item.categoryId().equals(categoryId.toString()))
                .filter(item -> status == null || status.isBlank() || item.status().equals(status))
                .map(this::summary)
                .filter(item -> query.isEmpty()
                        || contains(item.stableCode(), query)
                        || contains(item.labelEn(), query)
                        || contains(item.labelAr(), query))
                .toList();
    }

    public ItemSummaryDto summary(ItemRow item) {
        Optional<VersionRow> current = currentOrLatestVersion(item);
        String labelEn = current.map(VersionRow::label).orElse("");
        String labelAr = current.map(version -> translations.resolve("ITEM", version.id(),
                "label", "ar", safe(version.label()))).orElse("");
        String standardSpecEn = current.map(VersionRow::standardSpec).orElse("");
        String standardSpecAr = current.map(version -> translations.resolve("ITEM", version.id(),
                "standardSpec", "ar", safe(version.standardSpec()))).orElse("");
        Map<String, Map<String, String>> fieldTranslations = current
                .map(version -> translations.view("ITEM", version.id(), itemSources(version)))
                .orElseGet(Map::of);
        String categoryLabelAr = translations.resolve("CATEGORY", item.categoryId(), "name", "ar",
                safe(item.categoryName()));
        String instruction = current.map(VersionRow::instruction).orElse("");
        return new ItemSummaryDto(
                UUID.fromString(item.id()), item.stableCode(), UUID.fromString(item.categoryId()),
                item.categoryName(), categoryLabelAr, item.status(),
                current.map(VersionRow::versionNo).orElse(null),
                labelEn, instruction,
                item.sampleData(), "",
                current.map(VersionRow::measurementUnit).orElse(""),
                current.map(VersionRow::sensorTool).orElse(""),
                standardSpecEn,
                current.map(VersionRow::safetyCritical).orElse(false),
                current.map(VersionRow::multiPoint).orElse(false),
                current.map(VersionRow::maxTyreAgeYears).orElse(null),
                current.map(VersionRow::allowFreeTextNote).orElse(false),
                item.sortOrder(),
                current.map(VersionRow::guideImageId).orElse(""),
                fieldTranslations, labelEn, labelAr, standardSpecEn, standardSpecAr, null,
                item.organisationId() == null ? null : item.organisationId().toString());
    }

    public ItemDetailDto itemDetail(UUID itemId) {
        ItemRow item = item(itemId.toString()).orElseThrow(ApiException::notFound);
        List<ItemVersionDto> versions = versions(item.id()).stream().map(this::toVersionDto).toList();
        return new ItemDetailDto(summary(item), versions, null);
    }

    public List<ItemVersionDto> listVersions(UUID itemId) {
        item(itemId.toString()).orElseThrow(ApiException::notFound);
        return versions(itemId.toString()).stream().map(this::toVersionDto).toList();
    }

    public List<PublishedItemDto> publishedItems(String search, UUID categoryId) {
        return publishedItems(search, categoryId, null);
    }

    /**
     * C6-01: a tenant sees only platform-global published items plus its own
     * organisation's; a platform caller (null org) sees every scope.
     */
    public List<PublishedItemDto> publishedItems(String search, UUID categoryId,
                                                 UUID viewerOrganisationId) {
        String query = search == null ? "" : search.trim().toLowerCase();
        return items().stream()
                .filter(item -> viewerOrganisationId == null
                        || item.organisationId() == null
                        || viewerOrganisationId.equals(item.organisationId()))
                .filter(item -> "PUBLISHED".equals(item.status()))
                .filter(item -> categoryId == null || item.categoryId().equals(categoryId.toString()))
                .map(item -> currentOrLatestVersion(item)
                        .filter(version -> "PUBLISHED".equals(version.status()))
                        .map(version -> publishedItem(item, version))
                        .orElse(null))
                .filter(java.util.Objects::nonNull)
                .filter(item -> query.isEmpty()
                        || contains(item.stableCode(), query)
                        || contains(item.labelEn(), query)
                        || contains(item.labelAr(), query)
                        || contains(item.categoryLabelEn(), query)
                        || contains(item.categoryLabelAr(), query))
                .toList();
    }

    public PublishedItemDto publishedItem(UUID versionId) {
        return publishedItem(versionId, null);
    }

    /** C6-01: cross-tenant version ids answer the same neutral 404. */
    public PublishedItemDto publishedItem(UUID versionId, UUID viewerOrganisationId) {
        VersionRow version = version(versionId.toString()).orElseThrow(ApiException::notFound);
        if (!"PUBLISHED".equals(version.status())) {
            throw ApiException.notFound();
        }
        ItemRow item = item(version.itemId()).orElseThrow(ApiException::notFound);
        if (!"PUBLISHED".equals(item.status())) {
            throw ApiException.notFound();
        }
        if (viewerOrganisationId != null && item.organisationId() != null
                && !viewerOrganisationId.equals(item.organisationId())) {
            throw ApiException.notFound();
        }
        return publishedItem(item, version);
    }

    public ItemDetailDto createItem(UUID categoryId, String stableCode, boolean sampleData,
                                    int sortOrder, String label, String instruction,
                                    String standardSpec,
                                    Map<String, Map<String, String>> fieldTranslations,
                                    String measurementUnit, String sensorTool,
                                    boolean safetyCritical, boolean multiPoint,
                                    Integer maxTyreAgeYears, boolean allowFreeTextNote,
                                    List<String> resultOptions, String severityPolicy,
                                    String applicability, List<String> reasonCodes,
                                    String noteRequirement, String evidenceRequirement,
                                    int minPhotos, List<UUID> equipmentIds, UUID guideImageId,
                                    UUID organisationId) {
        String itemId = UuidV7.generate().toString();
        String versionId = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_items
                    (id, stable_code, category_id, status, current_published_version_id,
                     sample_data, sort_order, organisation_id, created_at, updated_at, version)
                VALUES (?, ?, ?, 'DRAFT', NULL, ?, ?, ?, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, itemId, stableCode, categoryId.toString(), sampleData, sortOrder,
                UuidBinaryConverter.toBytes(organisationId));
        jdbc.update("""
                INSERT INTO platform_item_versions
                    (id, item_id, version_no, status, label, instruction, standard_spec,
                     measurement_unit, sensor_tool,
                     safety_critical, multi_point, max_tyre_age_years, allow_free_text_note,
                     result_options_json, severity_policy_json, applicability_json, reason_codes_json,
                     note_requirement, evidence_requirement, min_photos, equipment_ids_json,
                     guide_image_id, published_at, published_by, created_at, updated_at, version)
                VALUES (?, ?, 1, 'DRAFT', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                        ?, NULL, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, versionId, itemId, label, instruction, standardSpec,
                measurementUnit, sensorTool, safetyCritical,
                multiPoint, maxTyreAgeYears, allowFreeTextNote, json(resultOptions),
                blankTo(severityPolicy, "{}"), blankTo(applicability, "{}"), json(reasonCodes),
                blankTo(noteRequirement, "OPTIONAL"), blankTo(evidenceRequirement, "NONE"),
                Math.max(0, minPhotos), json(equipmentIds == null ? List.of()
                        : equipmentIds.stream().map(UUID::toString).toList()),
                guideImageId == null ? null : guideImageId.toString());
        translations.saveOverlays("ITEM", versionId, fieldTranslations, "APPROVED");
        itemConfig.replaceVersionLists(versionId, resultOptions, reasonCodes, equipmentIds);
        return itemDetail(UUID.fromString(itemId));
    }

    public ItemDetailDto createDraft(UUID itemId) {
        ItemRow item = item(itemId.toString()).orElseThrow(ApiException::notFound);
        if ("RETIRED".equals(item.status())) {
            throw ApiException.conflict("ITEM_RETIRED", "Retired items cannot be edited");
        }
        VersionRow latest = latestVersion(itemId.toString())
                .orElseThrow(() -> ApiException.conflict("NO_VERSION", "Item has no version"));
        if ("DRAFT".equals(latest.status())) {
            throw ApiException.conflict("DRAFT_EXISTS",
                    "A draft already exists; edit it before creating another");
        }
        String draftId = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_item_versions
                    (id, item_id, version_no, status, label, instruction, standard_spec,
                     measurement_unit, sensor_tool,
                     safety_critical, multi_point, max_tyre_age_years, allow_free_text_note,
                     result_options_json, severity_policy_json, applicability_json, reason_codes_json,
                     note_requirement, evidence_requirement, min_photos, equipment_ids_json,
                     guide_image_id, published_at, published_by, created_at, updated_at, version)
                SELECT ?, item_id, ?, 'DRAFT', label, instruction, standard_spec,
                       measurement_unit, sensor_tool,
                       safety_critical, multi_point, max_tyre_age_years, allow_free_text_note,
                       result_options_json, severity_policy_json, applicability_json, reason_codes_json,
                       note_requirement, evidence_requirement, min_photos, equipment_ids_json,
                       guide_image_id, NULL, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
                FROM platform_item_versions WHERE id = ?
                """, draftId, latest.versionNo() + 1, latest.id());
        translations.saveOverlays("ITEM", draftId,
                translations.view("ITEM", latest.id(), itemSources(latest)), "APPROVED");
        return itemDetail(itemId);
    }

    /**
     * C3-01: duplicates the latest version of an item into a brand-new DRAFT
     * item (new item/version identity, own lifecycle). Every child row is
     * re-inserted under the new version id - translations, issue fields,
     * bands, evidence rules and list payloads - so the copy shares no rows
     * with the original. Option-set references stay shared.
     */
    public ItemDetailDto duplicateItem(UUID sourceItemId, String stableCode,
                                       UUID organisationId) {
        ItemRow source = item(sourceItemId.toString()).orElseThrow(ApiException::notFound);
        VersionRow version = latestVersion(source.id())
                .orElseThrow(() -> ApiException.conflict("NO_VERSION", "Item has no version"));
        String itemId = UuidV7.generate().toString();
        String versionId = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_items
                    (id, stable_code, category_id, status, current_published_version_id,
                     sample_data, sort_order, organisation_id, created_at, updated_at, version)
                VALUES (?, ?, ?, 'DRAFT', NULL, ?, ?, ?, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, itemId, stableCode, source.categoryId(), source.sampleData(),
                source.sortOrder(), UuidBinaryConverter.toBytes(organisationId));
        jdbc.update("""
                INSERT INTO platform_item_versions
                    (id, item_id, version_no, status, label, instruction, standard_spec,
                     measurement_unit, sensor_tool,
                     safety_critical, multi_point, max_tyre_age_years, allow_free_text_note,
                     result_options_json, severity_policy_json, applicability_json, reason_codes_json,
                     note_requirement, evidence_requirement, min_photos, equipment_ids_json,
                     guide_image_id, published_at, published_by, created_at, updated_at, version)
                SELECT ?, ?, 1, 'DRAFT', ?, instruction, standard_spec,
                       measurement_unit, sensor_tool,
                       safety_critical, multi_point, max_tyre_age_years, allow_free_text_note,
                       result_options_json, severity_policy_json, applicability_json,
                       reason_codes_json, note_requirement, evidence_requirement, min_photos,
                       equipment_ids_json, guide_image_id, NULL, NULL,
                       CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
                FROM platform_item_versions WHERE id = ?
                """, versionId, itemId, copyLabel(version.label()), version.id());
        translations.saveOverlays("ITEM", versionId,
                translations.view("ITEM", version.id(), itemSources(version)), "APPROVED");
        itemConfig.copyVersionConfig(version.id(), versionId);
        return itemDetail(UUID.fromString(itemId));
    }

    private static String copyLabel(String label) {
        String base = label == null ? "" : label.trim();
        if (base.toLowerCase().endsWith("(copy)")) {
            return base;
        }
        String suffix = " (copy)";
        int keep = 200 - suffix.length();
        return (base.length() > keep ? base.substring(0, keep) : base) + suffix;
    }

    public VersionRow updateTranslation(UUID itemId, UUID versionId, String locale,
                                        String label, String instruction) {
        requireDraft(itemId, versionId);
        String language = translations.requireLanguage(locale);
        if (language.equals(translations.defaultCode())) {
            jdbc.update("""
                    UPDATE platform_item_versions
                    SET label = ?, instruction = ?, updated_at = CURRENT_TIMESTAMP,
                        version = version + 1
                    WHERE id = ?
                    """, blankTo(label, ""), blankTo(instruction, ""), versionId.toString());
            // Q125: a source edit outdated the overlays instead of deleting
            // them; MasterContentService then runs the canonical-change
            // publisher, which enqueues regeneration and keeps the audit trail.
            Map<String, String> changed = new LinkedHashMap<>();
            changed.put("label", blankTo(label, ""));
            changed.put("instruction", blankTo(instruction, ""));
            translations.markSourceChanged("ITEM", versionId.toString(), changed);
        } else {
            Map<String, Map<String, String>> overlays = new LinkedHashMap<>();
            overlays.put("label", Map.of(language, label == null ? "" : label));
            overlays.put("instruction", Map.of(language, instruction == null ? "" : instruction));
            translations.saveOverlays("ITEM", versionId.toString(), overlays, "APPROVED");
        }
        return version(versionId.toString()).orElseThrow();
    }

    public VersionRow updateRules(UUID itemId, UUID versionId, List<String> resultOptions,
                                  String severityPolicy, String applicability, List<String> reasonCodes,
                                  String noteRequirement, String evidenceRequirement, int minPhotos,
                                  List<UUID> equipmentIds, UUID guideImageId) {
        requireDraft(itemId, versionId);
        jdbc.update("""
                UPDATE platform_item_versions
                SET result_options_json = ?, severity_policy_json = ?, applicability_json = ?,
                    reason_codes_json = ?, note_requirement = ?, evidence_requirement = ?,
                    min_photos = ?, equipment_ids_json = ?, guide_image_id = ?,
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ?
                """, json(resultOptions), blankTo(severityPolicy, "{}"),
                blankTo(applicability, "{}"), json(reasonCodes),
                blankTo(noteRequirement, "OPTIONAL"), blankTo(evidenceRequirement, "NONE"),
                Math.max(0, minPhotos), json(equipmentIds == null ? List.of()
                        : equipmentIds.stream().map(UUID::toString).toList()),
                guideImageId == null ? null : guideImageId.toString(), versionId.toString());
        itemConfig.replaceVersionLists(versionId.toString(), resultOptions, reasonCodes,
                equipmentIds);
        return version(versionId.toString()).orElseThrow();
    }

    public VersionRow updateMetadata(UUID itemId, UUID versionId, String measurementUnit,
                                     String sensorTool, String standardSpec,
                                     Map<String, Map<String, String>> fieldTranslations,
                                     boolean safetyCritical, boolean multiPoint,
                                     Integer maxTyreAgeYears, boolean allowFreeTextNote,
                                     String guideImageId) {
        requireDraft(itemId, versionId);
        jdbc.update("""
                UPDATE platform_item_versions
                SET measurement_unit = ?, sensor_tool = ?, standard_spec = ?,
                    safety_critical = ?, multi_point = ?, max_tyre_age_years = ?,
                    allow_free_text_note = ?, guide_image_id = ?, updated_at = CURRENT_TIMESTAMP,
                    version = version + 1
                WHERE id = ?
                """, measurementUnit, sensorTool, standardSpec, safetyCritical,
                multiPoint, maxTyreAgeYears, allowFreeTextNote,
                guideImageId == null || guideImageId.isBlank() ? null : guideImageId,
                versionId.toString());
        // Q125: the standard spec is a source column too; mark its overlays
        // stale before the request translations are upserted with the new hash.
        translations.markSourceChanged("ITEM", versionId.toString(),
                Map.of("standardSpec", standardSpec == null ? "" : standardSpec));
        translations.saveOverlays("ITEM", versionId.toString(), fieldTranslations, "APPROVED");
        return version(versionId.toString()).orElseThrow();
    }

    public VersionRow publish(UUID itemId, UUID versionId, UUID actorId) {
        requireDraft(itemId, versionId);
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        jdbc.update("""
                UPDATE platform_item_versions
                SET status = 'PUBLISHED', published_at = ?, published_by = ?,
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ?
                """, now, actorId.toString(), versionId.toString());
        jdbc.update("""
                UPDATE platform_items
                SET status = 'PUBLISHED', current_published_version_id = ?,
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ?
                """, versionId.toString(), itemId.toString());
        return version(versionId.toString()).orElseThrow();
    }

    public ItemSummaryDto retireItem(UUID itemId) {
        ItemRow item = item(itemId.toString()).orElseThrow(ApiException::notFound);
        jdbc.update("""
                UPDATE platform_items SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP,
                    version = version + 1 WHERE id = ?
                """, itemId.toString());
        return summary(item(itemId.toString()).orElse(item));
    }

    public void reorderItems(List<String> orderedIds) {
        int order = 1;
        for (String id : orderedIds) {
            jdbc.update("""
                    UPDATE platform_items SET sort_order = ?, updated_at = CURRENT_TIMESTAMP
                    WHERE id = ?
                    """, order++, id);
        }
    }

    public void updateItemSortOrder(String itemId, int sortOrder) {
        jdbc.update("""
                UPDATE platform_items SET sort_order = ?, updated_at = CURRENT_TIMESTAMP,
                    version = version + 1 WHERE id = ?
                """, sortOrder, itemId);
    }

    public VersionRow requireDraft(UUID itemId, UUID versionId) {
        VersionRow version = version(versionId.toString()).orElseThrow(ApiException::notFound);
        if (!version.itemId().equals(itemId.toString())) {
            throw ApiException.notFound();
        }
        if (!"DRAFT".equals(version.status())) {
            throw ApiException.conflict("VERSION_IMMUTABLE",
                    "Published versions cannot be edited");
        }
        return version;
    }

    /**
     * C3-03 optimistic guard: reads the version counter under a row lock so
     * two concurrent saves serialise here - the second sees the first's
     * committed counter and fails instead of overwriting it.
     */
    public void requireVersion(String versionId, int expectedVersion) {
        Integer current = jdbc.queryForObject(
                "SELECT version FROM platform_item_versions WHERE id = ? FOR UPDATE",
                Integer.class, versionId);
        if (current == null) {
            throw ApiException.notFound();
        }
        if (current != expectedVersion) {
            throw ApiException.versionConflict(
                    "This draft changed since it was loaded; reload before saving");
        }
    }

    private static final String VERSION_SELECT = """
            SELECT id, item_id, version_no, status, label, instruction, standard_spec,
                   measurement_unit, sensor_tool, safety_critical, multi_point, max_tyre_age_years,
                   allow_free_text_note, result_options_json, severity_policy_json,
                   applicability_json, reason_codes_json, note_requirement,
                   evidence_requirement, min_photos, equipment_ids_json, guide_image_id,
                   published_at, published_by, version
            FROM platform_item_versions
            """;

    public Optional<VersionRow> version(String versionId) {
        return jdbc.query(VERSION_SELECT + " WHERE id = ?", VERSION_MAPPER, versionId)
                .stream().findFirst();
    }

    public List<VersionRow> versions(String itemId) {
        return jdbc.query(VERSION_SELECT + " WHERE item_id = ? ORDER BY version_no DESC",
                VERSION_MAPPER, itemId);
    }

    public Optional<VersionRow> latestVersion(String itemId) {
        return jdbc.query(VERSION_SELECT + " WHERE item_id = ? ORDER BY version_no DESC",
                VERSION_MAPPER, itemId).stream().findFirst();
    }

    public Optional<VersionRow> currentOrLatestVersion(ItemRow item) {
        if (item.currentPublishedVersionId() != null) {
            Optional<VersionRow> published = version(item.currentPublishedVersionId());
            if (published.isPresent()) {
                return published;
            }
        }
        return latestVersion(item.id());
    }

    private static final RowMapper<VersionRow> VERSION_MAPPER = (rs, i) -> new VersionRow(
            rs.getString("id"), rs.getString("item_id"), rs.getInt("version_no"),
            rs.getString("status"), rs.getString("label"), rs.getString("instruction"),
            rs.getString("standard_spec"),
            rs.getString("measurement_unit"), rs.getString("sensor_tool"),
            rs.getBoolean("safety_critical"), rs.getBoolean("multi_point"),
            (Integer) rs.getObject("max_tyre_age_years"), rs.getBoolean("allow_free_text_note"),
            rs.getString("result_options_json"), rs.getString("severity_policy_json"),
            rs.getString("applicability_json"), rs.getString("reason_codes_json"),
            rs.getString("note_requirement"), rs.getString("evidence_requirement"),
            rs.getInt("min_photos"), rs.getString("equipment_ids_json"),
            rs.getString("guide_image_id"),
            rs.getObject("published_at", LocalDateTime.class), rs.getString("published_by"),
            rs.getInt("version"));

    private Map<String, String> itemSources(VersionRow row) {
        Map<String, String> sources = new LinkedHashMap<>();
        sources.put("label", safe(row.label()));
        sources.put("instruction", safe(row.instruction()));
        sources.put("standardSpec", safe(row.standardSpec()));
        return sources;
    }

    private ItemVersionDto toVersionDto(VersionRow row) {
        Map<String, Map<String, String>> fieldTranslations =
                translations.view("ITEM", row.id(), itemSources(row));
        String labelAr = translations.resolve("ITEM", row.id(), "label", "ar", safe(row.label()));
        String instructionAr = translations.resolve("ITEM", row.id(), "instruction", "ar",
                safe(row.instruction()));
        return new ItemVersionDto(UUID.fromString(row.id()), row.versionNo(), row.status(),
                itemConfig.resultOptions(row.id()), row.severityPolicyJson(),
                row.applicabilityJson(), itemConfig.reasonCodes(row.id()),
                row.noteRequirement(), row.evidenceRequirement(), row.minPhotos(),
                itemConfig.equipmentIds(row.id()),
                row.guideImageId() == null || row.guideImageId().isBlank()
                        ? null : UUID.fromString(row.guideImageId()),
                row.publishedAt() == null ? "" : row.publishedAt().toString(),
                safe(row.label()), safe(row.instruction()), safe(row.standardSpec()),
                fieldTranslations, safe(row.label()), labelAr,
                safe(row.instruction()), instructionAr, null, row.rowVersion());
    }

    private PublishedItemDto publishedItem(ItemRow item, VersionRow version) {
        ItemVersionDto versionDto = toVersionDto(version);
        String labelAr = translations.resolve("ITEM", version.id(), "label", "ar",
                safe(version.label()));
        String categoryLabelAr = translations.resolve("CATEGORY", item.categoryId(), "name", "ar",
                safe(item.categoryName()));
        return new PublishedItemDto(UUID.fromString(item.id()), UUID.fromString(version.id()),
                item.stableCode(), UUID.fromString(item.categoryId()),
                item.categoryName(), categoryLabelAr,
                safe(version.label()), safe(version.instruction()),
                safe(version.label()), labelAr, item.sampleData(), versionDto);
    }

    private String json(Object value) {
        try {
            return objectMapper.writeValueAsString(value == null ? List.of() : value);
        } catch (Exception ex) {
            return "[]";
        }
    }

    private static boolean contains(String value, String query) {
        return value != null && value.toLowerCase().contains(query);
    }

    private static String blankTo(String value, String fallback) {
        return value == null || value.isBlank() ? fallback : value;
    }

    private static String safe(String value) {
        return value == null ? "" : value;
    }

    // --------------------------------------------------------- guide images

    public List<GuideImageDto> guideImages() {
        return jdbc.query("""
                SELECT id, storage_key, content_hash, mime, bytes, status, licence_note, alt,
                       uploaded_by, created_at
                FROM platform_guide_images WHERE status = 'ACTIVE' ORDER BY created_at DESC
                """, GUIDE_MAPPER).stream().map(this::toGuideDto).toList();
    }

    public GuideImageRow createGuideImage(String storageKey, byte[] hash, String mime, long bytes,
                                          String licenceNote, String alt,
                                          Map<String, Map<String, String>> fieldTranslations,
                                          UUID uploadedBy) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_guide_images
                    (id, storage_key, content_hash, mime, bytes, status, licence_note, alt,
                     uploaded_by, created_at, updated_at, version)
                VALUES (?, ?, ?, ?, ?, 'ACTIVE', ?, ?, ?, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, id, storageKey, hash, mime, bytes, licenceNote, alt,
                uploadedBy == null ? null : uploadedBy.toString());
        translations.saveOverlays("GUIDE_IMAGE", id, fieldTranslations, "APPROVED");
        return guideImage(id).orElseThrow();
    }

    public Optional<GuideImageRow> guideImage(String id) {
        return jdbc.query("""
                SELECT id, storage_key, content_hash, mime, bytes, status, licence_note, alt,
                       uploaded_by, created_at
                FROM platform_guide_images WHERE id = ?
                """, GUIDE_MAPPER, id).stream().findFirst();
    }

    public void retireGuideImage(String id) {
        jdbc.update("""
                UPDATE platform_guide_images SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP,
                    version = version + 1 WHERE id = ?
                """, id);
    }

    public GuideImageDto toGuideDto(GuideImageRow row) {
        Map<String, Map<String, String>> fieldTranslations =
                translations.view("GUIDE_IMAGE", row.id(), Map.of("alt", safe(row.alt())));
        String altAr = translations.resolve("GUIDE_IMAGE", row.id(), "alt", "ar", safe(row.alt()));
        return new GuideImageDto(UUID.fromString(row.id()), row.status(), row.mime(), row.bytes(),
                row.licenceNote(), safe(row.alt()),
                "/api/v1/platform/master/guide-images/" + row.id() + "/content",
                fieldTranslations, safe(row.alt()), altAr);
    }

    private static final RowMapper<GuideImageRow> GUIDE_MAPPER = (rs, i) -> new GuideImageRow(
            rs.getString("id"), rs.getString("storage_key"), rs.getBytes("content_hash"),
            rs.getString("mime"), rs.getLong("bytes"), rs.getString("status"),
            rs.getString("licence_note"), rs.getString("alt"),
            rs.getString("uploaded_by"), rs.getObject("created_at", LocalDateTime.class));

    @SuppressWarnings("unused")
    private static List<String> empty() {
        return new ArrayList<>();
    }
}


