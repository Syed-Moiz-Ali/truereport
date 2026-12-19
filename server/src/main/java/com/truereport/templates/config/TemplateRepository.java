package com.truereport.templates.config;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.jdbc.JdbcTime;
import com.truereport.shared.taxonomy.JobStatuses;
import com.truereport.shared.uuid.UuidV7;
import com.truereport.templates.TemplateStageSettings;
import com.truereport.templates.TemplateStageStore;
import com.truereport.templates.config.PlatformTemplateDtos.ChangeRequestDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateSummaryDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateUsageDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateVersionDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateVersionSummaryDto;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

@Repository
public class TemplateRepository {

    private final JdbcTemplate jdbc;
    private final DynamicContentTranslations translations;
    private final TemplateStageStore stages;
    private final TemplateStageSettings stageSettings;

    public TemplateRepository(JdbcTemplate jdbc, DynamicContentTranslations translations,
                              TemplateStageStore stages, TemplateStageSettings stageSettings) {
        this.jdbc = jdbc;
        this.translations = translations;
        this.stages = stages;
        this.stageSettings = stageSettings;
    }

    // --------------------------------------------------------------- templates

    public List<TemplateSummaryDto> findAll() {
        return findAll(false);
    }

    public List<TemplateSummaryDto> findAll(boolean publishedOnly) {
        return findAll(publishedOnly, null);
    }

    /**
     * FIX.4/IMP-09 + TPL3-02: {@code status} filters across BOTH template axes
     * (TPL0-AUDIT A3). A template matches when its own status equals the
     * value ({@code platform_templates.status}: DRAFT, ACTIVE, RETIRED - the
     * template axis) or when any of its versions has that status
     * ({@code platform_template_versions.status}: DRAFT, PENDING_APPROVAL,
     * PUBLISHED, RETIRED - the version axis). The allowed values are
     * {@link com.truereport.shared.taxonomy.TemplateStatuses#ALL}, validated
     * by the service; DRAFT and RETIRED exist on both axes and therefore
     * match either.
     *
     * <p>{@code PENDING_APPROVAL} keeps its original meaning exactly: no
     * template row can carry that status (the V146 CHECK allows only
     * DRAFT/ACTIVE/RETIRED), so the filter stays version-axis-only, sorted
     * richest-first by submission time with submitter identity populated.</p>
     */
    public List<TemplateSummaryDto> findAll(boolean publishedOnly, String status) {
        boolean pendingOnly = "PENDING_APPROVAL".equals(status);
        boolean filtered = status != null;
        String filter = filtered ? status : "";
        List<TemplateRow> rows = jdbc.query("""
                SELECT id, code, name, description, status,
                       current_published_version_id
                FROM platform_templates
                WHERE scope = 'PLATFORM'
                  AND (? = FALSE OR (status = 'ACTIVE'
                       AND current_published_version_id IS NOT NULL))
                  AND (? = FALSE OR platform_templates.status = ?
                       OR EXISTS (
                           SELECT 1 FROM platform_template_versions v
                           WHERE v.template_id = platform_templates.id
                             AND v.status = ?))
                ORDER BY code
                """, templateRowMapper(), publishedOnly, filtered, filter, filter);
        if (rows.isEmpty()) {
            return List.of();
        }
        Map<String, List<TemplateVersionSummaryDto>> versionsByTemplate =
                versionsByTemplateIds(rows.stream().map(TemplateRow::id).toList());
        Map<String, PendingInfo> pendingByVersion = pendingInfo(versionsByTemplate.values().stream()
                .flatMap(List::stream)
                .filter(v -> "PENDING_APPROVAL".equals(v.status()))
                .map(TemplateVersionSummaryDto::id)
                .toList());
        Map<String, TemplateUsageDto> usageByTemplate = usageByTemplateIds(
                rows.stream().map(TemplateRow::id).toList());
        List<TemplateSummaryDto> result = new ArrayList<>(rows.size());
        for (TemplateRow row : rows) {
            result.add(toSummary(row, versionsByTemplate.getOrDefault(row.id(), List.of()),
                    pendingByVersion, usageByTemplate.getOrDefault(row.id(), TemplateUsageDto.NONE)));
        }
        if (pendingOnly) {
            result.sort((a, b) -> {
                String left = a.submittedAt() == null ? "" : a.submittedAt();
                String right = b.submittedAt() == null ? "" : b.submittedAt();
                return right.compareTo(left);
            });
        }
        return result;
    }

    private record PendingInfo(String submittedById, String submittedBy, String submittedAt) {
    }

    private Map<String, PendingInfo> pendingInfo(List<String> pendingVersionIds) {
        if (pendingVersionIds.isEmpty()) {
            return Map.of();
        }
        String placeholders = String.join(",",
                java.util.Collections.nCopies(pendingVersionIds.size(), "?"));
        Map<String, PendingInfo> byVersion = new LinkedHashMap<>();
        Map<String, String> nameByUserId = new LinkedHashMap<>();
        jdbc.query("""
                SELECT entity_id, proposed_by, proposed_at
                FROM platform_change_requests
                WHERE entity_type = 'TEMPLATE_VERSION' AND action_code = 'PUBLISH'
                  AND status = 'PENDING' AND entity_id IN (%s)
                ORDER BY proposed_at DESC
                """.formatted(placeholders), rs -> {
            String versionId = rs.getString("entity_id");
            String proposedBy = rs.getString("proposed_by");
            String submittedAt = timestampString(rs, "proposed_at");
            String display = nameByUserId.computeIfAbsent(proposedBy, this::userDisplayName);
            byVersion.putIfAbsent(versionId, new PendingInfo(proposedBy, display, submittedAt));
        }, pendingVersionIds.toArray());
        return byVersion;
    }

    private String userDisplayName(String userId) {
        if (userId == null || userId.isBlank()) {
            return null;
        }
        return jdbc.query("""
                SELECT display_name, email FROM users
                WHERE HEX(id) = REPLACE(UPPER(?), '-', '')
                """, (rs, i) -> {
            String name = rs.getString(1);
            return name != null && !name.isBlank() ? name : rs.getString(2);
        }, userId).stream().findFirst().orElse(null);
    }

    public Optional<TemplateSummaryDto> findById(String id) {
        List<TemplateRow> rows = jdbc.query("""
                SELECT id, code, name, description, status,
                       current_published_version_id
                FROM platform_templates
                WHERE id = ? AND scope = 'PLATFORM'
                """, templateRowMapper(), id);
        if (rows.isEmpty()) {
            return Optional.empty();
        }
        Map<String, PendingInfo> pending = pendingInfo(versions(id).stream()
                .filter(v -> "PENDING_APPROVAL".equals(v.status()))
                .map(TemplateVersionSummaryDto::id)
                .toList());
        TemplateSummaryDto base = toSummary(rows.get(0), versions(id), pending, usage(id));
        String versionId = base.currentPublishedVersionId();
        if (versionId == null && !base.versions().isEmpty()) {
            versionId = base.versions().get(0).id();
        }
        List<TemplateCategoryDto> grouped = versionId == null
                ? List.of() : findVersion(base.id(), versionId)
                        .map(TemplateVersionDto::categories).orElse(List.of());
        return Optional.of(new TemplateSummaryDto(base.id(), base.code(), base.name(),
                base.description(), base.status(), base.currentPublishedVersionId(),
                base.versionCount(), base.currentVersionNo(), base.versions(), grouped,
                base.translations(), base.submittedById(), base.submittedBy(), base.submittedAt(),
                base.usage()));
    }

    public boolean codeExists(String code) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_templates WHERE code = ?", Integer.class, code);
        return count != null && count > 0;
    }

    public String insertTemplate(String code, String name, String description,
                                 Map<String, Map<String, String>> fieldTranslations) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_templates
                    (id, code, name, description, status, scope,
                     current_published_version_id, created_at, updated_at, version)
                VALUES (?, ?, ?, ?, 'DRAFT', 'PLATFORM', NULL,
                        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, id, code, name, description);
        translations.saveOverlays("TEMPLATE", id, fieldTranslations, "APPROVED");
        return id;
    }

    public void updateTemplate(String id, String name, String description,
                               Map<String, Map<String, String>> fieldTranslations) {
        jdbc.update("""
                UPDATE platform_templates
                SET name = COALESCE(?, name), description = COALESCE(?, description),
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ? AND scope = 'PLATFORM'
                """, name, description, id);
        translations.saveOverlays("TEMPLATE", id, fieldTranslations, "APPROVED");
    }

    public void retireTemplate(String id, String actorId) {
        jdbc.update("""
                UPDATE platform_templates
                SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ? AND scope = 'PLATFORM'
                """, id);
        jdbc.update("""
                UPDATE platform_change_requests
                SET status = 'REJECTED', decided_by = ?, decided_at = CURRENT_TIMESTAMP,
                    reason = COALESCE(reason, 'Template retired')
                WHERE entity_type = 'TEMPLATE_VERSION'
                  AND status = 'PENDING'
                  AND entity_id IN (SELECT id FROM platform_template_versions WHERE template_id = ?)
                """, actorId, id);
        jdbc.update("""
                UPDATE platform_template_versions
                SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP
                WHERE template_id = ? AND status <> 'RETIRED'
                """, id);
    }

    public void retirePriorPublishedVersions(String templateId, String activeVersionId) {
        jdbc.update("""
                UPDATE platform_template_versions
                SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP
                WHERE template_id = ? AND id <> ? AND status = 'PUBLISHED'
                """, templateId, activeVersionId);
    }

    public void setCurrentPublishedVersion(String templateId, String versionId) {
        jdbc.update("""
                UPDATE platform_templates
                SET current_published_version_id = ?, updated_at = CURRENT_TIMESTAMP,
                    version = version + 1
                WHERE id = ? AND scope = 'PLATFORM'
                """, versionId, templateId);
    }

    public void setTemplateStatus(String templateId, String status) {
        jdbc.update("""
                UPDATE platform_templates
                SET status = ?, updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ? AND scope = 'PLATFORM'
                """, status, templateId);
    }

    // ---------------------------------------------------------------- versions

    public List<TemplateVersionSummaryDto> versions(String templateId) {
        return jdbc.query("""
                SELECT id, version_no, status, published_at
                FROM platform_template_versions
                WHERE template_id = ?
                ORDER BY version_no DESC
                """, (rs, i) -> new TemplateVersionSummaryDto(
                rs.getString("id"), rs.getInt("version_no"), rs.getString("status"),
                timestampString(rs, "published_at")), templateId);
    }

    public Optional<TemplateVersionDto> findVersion(String templateId, String versionId) {
        List<VersionRow> rows = jdbc.query("""
                SELECT id, template_id, version_no, status, published_at, published_by,
                       self_service_enabled
                FROM platform_template_versions
                WHERE id = ? AND template_id = ?
                """, versionRowMapper(), versionId, templateId);
        if (rows.isEmpty()) {
            return Optional.empty();
        }
        VersionRow row = rows.get(0);
        List<TemplateCategoryDto> categories = categories(row.id());
        int itemCount = categories.stream().mapToInt(TemplateCategoryDto::includedCount).sum();
        return Optional.of(new TemplateVersionDto(row.id(), row.templateId(), row.versionNo(),
                row.status(), row.publishedAt(), row.publishedBy(), row.selfServiceEnabled(),
                categories.size(), itemCount, categories, stages.stages(row.id()),
                stageSettings.enabled()));
    }

    public Optional<VersionRow> findVersionRow(String versionId) {
        return jdbc.query("""
                SELECT id, template_id, version_no, status, published_at, published_by,
                       self_service_enabled
                FROM platform_template_versions
                WHERE id = ?
                """, versionRowMapper(), versionId).stream().findFirst();
    }

    public Optional<VersionRow> findLatestVersion(String templateId) {
        return jdbc.query("""
                SELECT id, template_id, version_no, status, published_at, published_by,
                       self_service_enabled
                FROM platform_template_versions
                WHERE template_id = ?
                ORDER BY version_no DESC
                """, versionRowMapper(), templateId).stream().findFirst();
    }

    public String insertVersion(String templateId, int versionNo, String status) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_template_versions
                    (id, template_id, version_no, status, published_at, published_by,
                     created_at, updated_at)
                VALUES (?, ?, ?, ?, NULL, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                """, id, templateId, versionNo, status);
        return id;
    }

    public void updateVersionStatus(String versionId, String status, String publishedBy) {
        if ("PUBLISHED".equals(status)) {
            jdbc.update("""
                    UPDATE platform_template_versions
                    SET status = ?, published_by = ?, published_at = CURRENT_TIMESTAMP,
                        updated_at = CURRENT_TIMESTAMP
                    WHERE id = ?
                    """, status, publishedBy, versionId);
        } else {
            jdbc.update("""
                    UPDATE platform_template_versions
                    SET status = ?, published_by = ?, updated_at = CURRENT_TIMESTAMP
                    WHERE id = ?
                    """, status, publishedBy, versionId);
        }
    }

    /**
     * JC-03: the technician self-service opt-in is an availability flag, not
     * content, so it can be toggled on any version (draft or published).
     */
    public void updateSelfService(String versionId, boolean enabled) {
        jdbc.update("""
                UPDATE platform_template_versions
                SET self_service_enabled = ?, updated_at = CURRENT_TIMESTAMP
                WHERE id = ?
                """, enabled, versionId);
    }

    public int latestVersionNo(String templateId) {
        Integer value = jdbc.queryForObject("""
                SELECT COALESCE(MAX(version_no), 0) FROM platform_template_versions
                WHERE template_id = ?
                """, Integer.class, templateId);
        return value == null ? 0 : value;
    }

    // -------------------------------------------------------------- categories

    public List<TemplateCategoryDto> categories(String templateVersionId) {
        List<TemplateItemDto> allItems = items(templateVersionId);
        Map<String, List<TemplateItemDto>> itemsByCategory = new LinkedHashMap<>();
        for (TemplateItemDto item : allItems) {
            itemsByCategory.computeIfAbsent(item.categoryId(), ignored -> new ArrayList<>())
                    .add(item);
        }
        return jdbc.query("""
                SELECT tc.category_id, tc.sort_order, tc.included,
                       c.code AS category_code, c.name AS category_name,
                       (SELECT COUNT(*) FROM platform_items i
                        WHERE i.category_id = tc.category_id AND i.status <> 'RETIRED') AS item_count
                FROM platform_template_categories tc
                JOIN platform_categories c ON c.id = tc.category_id
                WHERE tc.template_version_id = ?
                ORDER BY tc.sort_order, c.sort_order, c.code
                """, (rs, i) -> {
                    String categoryId = rs.getString("category_id");
                    List<TemplateItemDto> categoryItems = itemsByCategory
                            .getOrDefault(categoryId, List.of());
                    int includedCount = (int) categoryItems.stream()
                            .filter(TemplateItemDto::included).count();
                    String name = rs.getString("category_name");
                    Map<String, Map<String, String>> fields = translations.view(
                            "CATEGORY", categoryId, Map.of("name", name == null ? "" : name));
                    return new TemplateCategoryDto(
                            categoryId,
                            rs.getString("category_code"),
                            name,
                            rs.getInt("sort_order"),
                            rs.getInt("item_count"),
                            includedCount,
                            rs.getBoolean("included"),
                            categoryItems,
                            fields);
                }, templateVersionId);
    }

    public void replaceCategories(String templateVersionId,
                                  List<TemplateCategoryRequest> requests) {
        List<TemplateCategoryRequest> rows = requests == null ? List.of() : requests;
        Set<String> categories = new HashSet<>();
        for (TemplateCategoryRequest request : rows) {
            if (request.categoryId() == null || request.categoryId().isBlank()) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                        "TEMPLATE_CATEGORY_REQUIRED", "error.template.categoryRequired",
                        "A category id is required for every template category");
            }
            if (!categories.add(request.categoryId())) {
                throw new ApiException(HttpStatus.CONFLICT, "DUPLICATE_TEMPLATE_CATEGORY",
                        "error.template.duplicateCategory",
                        "A category can only appear once in a template version");
            }
            if (!categoryExists(request.categoryId())) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                        "TEMPLATE_CATEGORY_NOT_FOUND", "error.template.categoryNotFound",
                        "Category " + request.categoryId() + " does not exist");
            }
        }

        jdbc.update("DELETE FROM platform_template_categories WHERE template_version_id = ?",
                templateVersionId);
        if (categories.isEmpty()) {
            jdbc.update("DELETE FROM platform_template_items WHERE template_version_id = ?",
                    templateVersionId);
            return;
        }

        int index = 0;
        for (TemplateCategoryRequest request : rows) {
            boolean included = request.included() == null || request.included();
            int sortOrder = request.sortOrder() == null ? index : request.sortOrder();
            jdbc.update("""
                    INSERT INTO platform_template_categories
                        (id, template_version_id, category_id, sort_order, included)
                    VALUES (?, ?, ?, ?, ?)
                    """, UuidV7.generate().toString(), templateVersionId,
                    request.categoryId(), sortOrder, included);
            index++;
        }

        String placeholders = String.join(",", java.util.Collections.nCopies(categories.size(), "?"));
        List<Object> args = new ArrayList<>();
        args.add(templateVersionId);
        args.addAll(categories);
        jdbc.update("""
                DELETE FROM platform_template_items
                WHERE template_version_id = ? AND category_id NOT IN (%s)
                """.formatted(placeholders), args.toArray());
    }

    // ------------------------------------------------------------------- items

    public List<TemplateItemDto> items(String templateVersionId) {
        return jdbc.query("""
                SELECT ti.id, ti.item_version_id, ti.sort_order, ti.included, ti.category_id,
                       v.item_id, v.label,
                       i.stable_code, i.status AS item_status
                FROM platform_template_items ti
                LEFT JOIN platform_item_versions v ON v.id = ti.item_version_id
                LEFT JOIN platform_items i ON i.id = v.item_id
                WHERE ti.template_version_id = ?
                ORDER BY ti.sort_order, i.sort_order, i.stable_code
                """, (rs, i) -> {
            String label = rs.getString("label");
            Map<String, Map<String, String>> fields = translations.view(
                    "ITEM", rs.getString("item_version_id"),
                    Map.of("label", label == null ? "" : label));
            return new TemplateItemDto(
                    rs.getString("id"),
                    rs.getString("item_id"),
                    rs.getString("item_version_id"),
                    rs.getString("stable_code"),
                    label,
                    rs.getString("category_id"),
                    rs.getInt("sort_order"),
                    rs.getBoolean("included"),
                    rs.getString("item_status"),
                    fields);
        }, templateVersionId);
    }

    public void replaceItems(String templateVersionId, List<TemplateItemRequest> requests) {
        List<TemplateItemRequest> rows = requests == null ? List.of() : requests;
        Map<String, String> itemCategories = new LinkedHashMap<>();
        Set<String> seen = new HashSet<>();
        for (TemplateItemRequest request : rows) {
            String itemVersionId = request.itemVersionId();
            if (itemVersionId == null || itemVersionId.isBlank()) {
                // TPL1-01: never drop an include path silently.
                throw ApiException.validation("TEMPLATE_ITEMS_INVALID",
                        "Every template item row must reference a master item version",
                        List.of(FieldIssue.of("itemVersionId", "TEMPLATE_ITEM_VERSION_REQUIRED",
                                "error.template.itemVersionRequired")));
            }
            if (!seen.add(itemVersionId)) {
                throw new ApiException(HttpStatus.CONFLICT, "DUPLICATE_TEMPLATE_ITEM",
                        "error.template.duplicateItem",
                        "A master item version can only appear once in a template");
            }
            String categoryId = request.categoryId();
            if (categoryId == null || categoryId.isBlank()) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                        "TEMPLATE_ITEM_CATEGORY_REQUIRED", "error.template.itemCategoryRequired",
                        "Every template item must declare its category");
            }
            String masterCategory = itemVersionCategory(itemVersionId).orElseThrow(() ->
                    new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                            "ITEM_VERSION_NOT_FOUND", "error.template.itemVersionNotFound",
                            "Master item version " + itemVersionId + " does not exist"));
            if (!masterCategory.equals(categoryId)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                        "ITEM_CATEGORY_MISMATCH", "error.template.itemCategoryMismatch",
                        "Item version " + itemVersionId + " does not belong to category "
                                + categoryId);
            }
            if (!categoryLinked(templateVersionId, categoryId)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                        "TEMPLATE_CATEGORY_NOT_LINKED", "error.template.categoryNotLinked",
                        "Category " + categoryId + " is not included in this template version");
            }
            itemCategories.put(itemVersionId, categoryId);
        }

        // TPL4-01: item rows are replaced wholesale, so stage assignments are
        // captured by pinned item version and restored for survivors - a
        // structure save must not silently drop the stage configuration.
        Map<String, String> stageByItemVersion = stages.stageIdByItemVersion(templateVersionId);
        jdbc.update("DELETE FROM platform_template_items WHERE template_version_id = ?",
                templateVersionId);
        int index = 0;
        for (TemplateItemRequest request : rows) {
            String itemVersionId = request.itemVersionId();
            boolean included = request.included() == null || request.included();
            int sortOrder = request.sortOrder() == null ? index : request.sortOrder();
            jdbc.update("""
                    INSERT INTO platform_template_items
                        (id, template_version_id, item_version_id, category_id, sort_order, included)
                    VALUES (?, ?, ?, ?, ?, ?)
                    """, UuidV7.generate().toString(), templateVersionId, itemVersionId,
                    itemCategories.get(itemVersionId), sortOrder, included);
            index++;
        }
        stages.restoreItemStages(templateVersionId, stageByItemVersion);
    }

    public void copyItems(String fromVersionId, String toVersionId) {
        List<CategoryRow> categories = jdbc.query("""
                SELECT category_id, sort_order, included
                FROM platform_template_categories
                WHERE template_version_id = ?
                ORDER BY sort_order
                """, (rs, i) -> new CategoryRow(rs.getString("category_id"),
                rs.getInt("sort_order"), rs.getBoolean("included")), fromVersionId);
        for (CategoryRow category : categories) {
            jdbc.update("""
                    INSERT INTO platform_template_categories
                        (id, template_version_id, category_id, sort_order, included)
                    VALUES (?, ?, ?, ?, ?)
                    """, UuidV7.generate().toString(), toVersionId, category.categoryId(),
                    category.sortOrder(), category.included());
        }
        List<ItemRow> rows = jdbc.query("""
                SELECT id, item_version_id, category_id, sort_order, included
                FROM platform_template_items
                WHERE template_version_id = ?
                ORDER BY sort_order, id
                """, itemRowMapper(), fromVersionId);
        for (ItemRow row : rows) {
            jdbc.update("""
                    INSERT INTO platform_template_items
                        (id, template_version_id, item_version_id, category_id, sort_order, included)
                    VALUES (?, ?, ?, ?, ?, ?)
                    """, UuidV7.generate().toString(), toVersionId, row.itemVersionId(),
                    row.categoryId(), row.sortOrder(), row.included());
        }
    }

    public int countItems(String templateVersionId) {
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_template_items
                WHERE template_version_id = ? AND included = TRUE
                """, Integer.class, templateVersionId);
        return count == null ? 0 : count;
    }

    public int countCategories(String templateVersionId) {
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_template_categories
                WHERE template_version_id = ? AND included = TRUE
                """, Integer.class, templateVersionId);
        return count == null ? 0 : count;
    }

    // --------------------------------------------------------- change requests

    public String createPendingChangeRequest(String entityType, String entityId, String actionCode,
                                             String payloadJson, String proposedBy) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_change_requests
                    (id, entity_type, entity_id, action_code, payload_json, status,
                     proposed_by, proposed_at)
                VALUES (?, ?, ?, ?, ?, 'PENDING', ?, CURRENT_TIMESTAMP)
                """, id, entityType, entityId, actionCode, payloadJson, proposedBy);
        return id;
    }

    public Optional<ChangeRequestDto> findPendingChangeRequest(String entityType, String entityId) {
        return jdbc.query("""
                SELECT id, entity_type, entity_id, action_code, status, proposed_by
                FROM platform_change_requests
                WHERE entity_type = ? AND entity_id = ? AND status = 'PENDING'
                ORDER BY proposed_at DESC
                """, (rs, i) -> new ChangeRequestDto(
                rs.getString("id"), rs.getString("entity_type"), rs.getString("entity_id"),
                rs.getString("action_code"), rs.getString("status"), rs.getString("proposed_by")),
                entityType, entityId).stream().findFirst();
    }

    public void approveChangeRequest(String requestId, String decidedBy) {
        jdbc.update("""
                UPDATE platform_change_requests
                SET status = 'APPROVED', decided_by = ?, decided_at = CURRENT_TIMESTAMP
                WHERE id = ?
                """, decidedBy, requestId);
    }

    public void rejectChangeRequest(String requestId, String decidedBy, String reason) {
        jdbc.update("""
                UPDATE platform_change_requests
                SET status = 'REJECTED', decided_by = ?, decided_at = CURRENT_TIMESTAMP,
                    reason = ?
                WHERE id = ?
                """, decidedBy, reason, requestId);
    }

    // ----------------------------------------------------------------- helpers

    private Map<String, List<TemplateVersionSummaryDto>> versionsByTemplateIds(
            List<String> templateIds) {
        if (templateIds.isEmpty()) {
            return Map.of();
        }
        String placeholders = String.join(",",
                java.util.Collections.nCopies(templateIds.size(), "?"));
        Map<String, List<TemplateVersionSummaryDto>> grouped = new LinkedHashMap<>();
        jdbc.query("""
                SELECT template_id, id, version_no, status, published_at
                FROM platform_template_versions
                WHERE template_id IN (%s)
                ORDER BY template_id, version_no DESC
                """.formatted(placeholders), rs -> {
            String templateId = rs.getString("template_id");
            grouped.computeIfAbsent(templateId, ignored -> new ArrayList<>())
                    .add(new TemplateVersionSummaryDto(
                            rs.getString("id"), rs.getInt("version_no"), rs.getString("status"),
                            timestampString(rs, "published_at")));
        }, templateIds.toArray());
        return grouped;
    }

    /**
     * TPL3-02: usage of a whole page of templates in ONE aggregate query over
     * the jobs pinned to any of their versions (no per-template round trip).
     * The open-status list comes from {@link JobStatuses#OPEN}, never from a
     * literal copy.
     */
    private Map<String, TemplateUsageDto> usageByTemplateIds(List<String> templateIds) {
        if (templateIds.isEmpty()) {
            return Map.of();
        }
        String placeholders = String.join(",",
                java.util.Collections.nCopies(templateIds.size(), "?"));
        String openPlaceholders = String.join(",",
                java.util.Collections.nCopies(JobStatuses.OPEN.size(), "?"));
        // Bind order follows the SQL text: the CASE list (SELECT) first, the
        // template ids (WHERE) second.
        List<Object> args = new ArrayList<>(JobStatuses.OPEN);
        args.addAll(templateIds);
        Map<String, TemplateUsageDto> usage = new LinkedHashMap<>();
        jdbc.query("""
                SELECT v.template_id,
                       COUNT(*) AS job_count,
                       COALESCE(SUM(CASE WHEN j.status IN (%s) THEN 1 ELSE 0 END), 0) AS active_count,
                       MAX(j.created_at) AS last_used_at
                FROM platform_jobs j
                JOIN platform_template_versions v ON v.id = j.template_version_id
                WHERE v.template_id IN (%s)
                GROUP BY v.template_id
                """.formatted(openPlaceholders, placeholders), rs -> {
            int jobCount = rs.getInt("job_count");
            int activeCount = rs.getInt("active_count");
            usage.put(rs.getString("template_id"),
                    new TemplateUsageDto(jobCount, activeCount,
                            timestampString(rs, "last_used_at"), activeCount > 0));
        }, args.toArray());
        return usage;
    }

    /** Detail usage: the same aggregate restricted to one template. */
    private TemplateUsageDto usage(String templateId) {
        return usageByTemplateIds(List.of(templateId))
                .getOrDefault(templateId, TemplateUsageDto.NONE);
    }

    private TemplateSummaryDto toSummary(TemplateRow row, List<TemplateVersionSummaryDto> versions) {
        return toSummary(row, versions, Map.of(), TemplateUsageDto.NONE);
    }

    private TemplateSummaryDto toSummary(TemplateRow row, List<TemplateVersionSummaryDto> versions,
                                         Map<String, PendingInfo> pendingByVersion,
                                         TemplateUsageDto usage) {
        Integer currentVersionNo = null;
        if (row.currentPublishedVersionId() != null) {
            for (TemplateVersionSummaryDto version : versions) {
                if (row.currentPublishedVersionId().equals(version.id())) {
                    currentVersionNo = version.versionNo();
                    break;
                }
            }
        }
        if (currentVersionNo == null && !versions.isEmpty()) {
            currentVersionNo = versions.get(0).versionNo();
        }
        PendingInfo pending = null;
        for (TemplateVersionSummaryDto version : versions) {
            if ("PENDING_APPROVAL".equals(version.status())) {
                pending = pendingByVersion.get(version.id());
                if (pending != null) {
                    break;
                }
            }
        }
        return new TemplateSummaryDto(row.id(), row.code(), row.name(),
                row.description(), row.status(), row.currentPublishedVersionId(),
                versions.size(), currentVersionNo, versions, List.of(),
                templateTranslations(row),
                pending == null ? null : pending.submittedById(),
                pending == null ? null : pending.submittedBy(),
                pending == null ? null : pending.submittedAt(),
                usage);
    }

    private Map<String, Map<String, String>> templateTranslations(TemplateRow row) {
        return translations.view("TEMPLATE", row.id(), Map.of(
                "name", row.name() == null ? "" : row.name(),
                "description", row.description() == null ? "" : row.description()));
    }

    private boolean categoryExists(String categoryId) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_categories WHERE id = ?", Integer.class, categoryId);
        return count != null && count > 0;
    }

    private boolean categoryLinked(String templateVersionId, String categoryId) {
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_template_categories
                WHERE template_version_id = ? AND category_id = ? AND included = TRUE
                """, Integer.class, templateVersionId, categoryId);
        return count != null && count > 0;
    }

    private Optional<String> itemVersionCategory(String itemVersionId) {
        return jdbc.query("""
                SELECT i.category_id
                FROM platform_item_versions v
                JOIN platform_items i ON i.id = v.item_id
                WHERE v.id = ?
                """, (rs, i) -> rs.getString(1), itemVersionId).stream().findFirst();
    }

    private static String timestampString(ResultSet rs, String column) throws SQLException {
        LocalDateTime value = JdbcTime.localDateTime(rs, column);
        return value == null ? null : value.toString();
    }

    private RowMapper<TemplateRow> templateRowMapper() {
        return (rs, i) -> new TemplateRow(
                rs.getString("id"),
                rs.getString("code"),
                rs.getString("name"),
                rs.getString("description"),
                rs.getString("status"),
                rs.getString("current_published_version_id"));
    }

    private RowMapper<VersionRow> versionRowMapper() {
        return (rs, i) -> new VersionRow(
                rs.getString("id"),
                rs.getString("template_id"),
                rs.getInt("version_no"),
                rs.getString("status"),
                timestampString(rs, "published_at"),
                rs.getString("published_by"),
                rs.getBoolean("self_service_enabled"));
    }

    private RowMapper<ItemRow> itemRowMapper() {
        return (rs, i) -> new ItemRow(
                rs.getString("id"),
                rs.getString("item_version_id"),
                rs.getString("category_id"),
                rs.getInt("sort_order"),
                rs.getBoolean("included"));
    }

    public record VersionRow(
            String id,
            String templateId,
            int versionNo,
            String status,
            String publishedAt,
            String publishedBy,
            boolean selfServiceEnabled
    ) {
    }

    private record TemplateRow(
            String id,
            String code,
            String name,
            String description,
            String status,
            String currentPublishedVersionId
    ) {
    }

    private record CategoryRow(
            String categoryId,
            int sortOrder,
            boolean included
    ) {
    }

    private record ItemRow(
            String id,
            String itemVersionId,
            String categoryId,
            int sortOrder,
            boolean included
    ) {
    }
}


