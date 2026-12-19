package com.truereport.templates.config;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.shared.error.ApiException;
import com.truereport.templates.TemplateStageSettings;
import com.truereport.templates.TemplateStageStore;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowCallbackHandler;
import org.springframework.jdbc.core.RowMapper;

import java.sql.ResultSet;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;

/**
 * FULLTEST F2 (templates/config): TemplateRepository branches the HTTP
 * suite misses — findAll delegates and empty-world short-circuit, the
 * pending-approval sort with submitter resolution (incl. blank proposer
 * and blank display-name fallbacks), findById/version empty results,
 * latest-version and version-number reads, template write paths
 * (update/retire cascade/status setters), category/item replace guards,
 * copyItems, and change-request CRUD. JdbcTemplate is doubled with
 * SQL-shape answers driving the real RowMappers and row handlers.
 *
 * <p>Documented unreachable: versionsByTemplateIds' empty-input guard
 * (findAll returns before calling it with no ids) and the two-arg
 * toSummary overload (no call sites).</p>
 */
class TemplateRepositoryTest {

    private JdbcTemplate jdbc;
    private DynamicContentTranslations translations;
    private TemplateRepository repository;

    private List<Map<String, Object>> templateRows = List.of();
    private List<Map<String, Object>> versionSummaryRows = List.of();
    private List<Map<String, Object>> versionRows = List.of();
    private List<Map<String, Object>> groupedVersionRows = List.of();
    private List<Map<String, Object>> pendingRows = List.of();
    private List<Map<String, Object>> usageRows = List.of();
    private List<Map<String, Object>> itemRows = List.of();
    private List<Map<String, Object>> categoryRows = List.of();
    private List<Map<String, Object>> copyCategoryRows = List.of();
    private List<Map<String, Object>> copyItemRows = List.of();
    private Map<String, Object> userRow = Map.of("col1", "Admin User", "col2", "admin@x.test");

    private static ResultSet rs(Map<String, Object> cols) throws Exception {
        ResultSet rs = Mockito.mock(ResultSet.class);
        Mockito.when(rs.getString(Mockito.anyString())).thenAnswer(invocation -> {
            Object value = cols.get(invocation.getArgument(0));
            return value == null ? null : value.toString();
        });
        Mockito.when(rs.getString(Mockito.anyInt())).thenAnswer(invocation -> {
            Object value = cols.get("col" + invocation.getArgument(0));
            return value == null ? null : value.toString();
        });
        Mockito.when(rs.getInt(Mockito.anyString()))
                .thenAnswer(invocation -> ((Number) cols.getOrDefault(invocation.getArgument(0), 0)).intValue());
        Mockito.when(rs.getBoolean(Mockito.anyString()))
                .thenAnswer(invocation -> (Boolean) cols.getOrDefault(invocation.getArgument(0), false));
        Mockito.when(rs.getObject(Mockito.anyString(), Mockito.eq(LocalDateTime.class)))
                .thenAnswer(invocation -> cols.get(invocation.getArgument(0)));
        return rs;
    }

    private static Map<String, Object> templateCols(String id, String currentPublishedId) {
        Map<String, Object> cols = new LinkedHashMap<>();
        cols.put("id", id);
        cols.put("code", "STD-" + id);
        cols.put("name", "Template " + id);
        cols.put("description", "Desc " + id);
        cols.put("status", "ACTIVE");
        cols.put("current_published_version_id", currentPublishedId);
        return cols;
    }

    private static Map<String, Object> versionSummaryCols(String id, String status, int versionNo) {
        Map<String, Object> cols = new LinkedHashMap<>();
        cols.put("id", id);
        cols.put("version_no", versionNo);
        cols.put("status", status);
        cols.put("published_at", LocalDateTime.of(2026, 1, 1, 10, 0));
        cols.put("template_id", "t1");
        return cols;
    }

    private static Map<String, Object> versionCols(String id, String templateId, String status) {
        Map<String, Object> cols = new LinkedHashMap<>(versionSummaryCols(id, status, 2));
        cols.put("template_id", templateId);
        cols.put("published_by", "user-1");
        return cols;
    }

    @BeforeEach
    @SuppressWarnings("unchecked")
    void setUp() throws Exception {
        jdbc = Mockito.mock(JdbcTemplate.class);
        translations = Mockito.mock(DynamicContentTranslations.class);
        Mockito.when(translations.view(anyString(), anyString(), any(Map.class)))
                .thenAnswer(invocation -> invocation.getArgument(2));
        TemplateStageStore stageStore = Mockito.mock(TemplateStageStore.class);
        Mockito.when(stageStore.stages(anyString())).thenReturn(List.of());
        Mockito.when(stageStore.stageIdByItemVersion(anyString())).thenReturn(Map.of());
        repository = new TemplateRepository(jdbc, translations, stageStore,
                new TemplateStageSettings(false));

        Mockito.when(jdbc.query(anyString(), any(RowMapper.class), any(Object[].class))).thenAnswer(invocation -> {
            String sql = invocation.getArgument(0);
            RowMapper<Object> mapper = invocation.getArgument(1);
            Object[] all = invocation.getArguments();
            Object firstArg = all.length > 2 ? all[2] : null;
            List<Map<String, Object>> rows;
            if (sql.contains("FROM platform_templates")) {
                rows = templateRows;
            } else if (sql.contains("WHERE id = ? AND template_id = ?")) {
                rows = "ghost".equals(firstArg) ? List.of() : versionRows;
            } else if (sql.contains("published_by")) {
                rows = versionRows;
            } else if (sql.contains("SELECT i.category_id")) {
                rows = List.of("iv-known", "iv-other").contains(firstArg)
                        ? List.of(Map.of("col1", "cat-1")) : List.of();
            } else if (sql.contains("FROM users")) {
                rows = List.of(userRow);
            } else if (sql.contains("SELECT category_id, sort_order, included")) {
                rows = copyCategoryRows;
            } else if (sql.contains("SELECT id, item_version_id, category_id, sort_order, included")) {
                rows = copyItemRows;
            } else if (sql.contains("FROM platform_template_items ti")) {
                rows = itemRows;
            } else if (sql.contains("FROM platform_template_categories tc")) {
                rows = categoryRows;
            } else if (sql.contains("FROM platform_template_versions")) {
                rows = versionSummaryRows;
            } else {
                rows = List.of();
            }
            List<Object> out = new ArrayList<>();
            for (Map<String, Object> cols : rows) {
                out.add(mapper.mapRow(rs(cols), 0));
            }
            return out;
        });

        Mockito.doAnswer(invocation -> {
            String sql = invocation.getArgument(0);
            RowCallbackHandler handler = invocation.getArgument(1);
            List<Map<String, Object>> rows = sql.contains("platform_change_requests")
                    ? pendingRows
                    : sql.contains("FROM platform_jobs") ? usageRows : groupedVersionRows;
            for (Map<String, Object> cols : rows) {
                handler.processRow(rs(cols));
            }
            return null;
        }).when(jdbc).query(anyString(), any(RowCallbackHandler.class), any(Object[].class));
    }

    @Test
    void findAllDelegatesAndShortCircuitsEmptyWorld() {
        templateRows = List.of();
        assertTrue(repository.findAll().isEmpty());
        assertTrue(repository.findAll(true).isEmpty());
        assertTrue(repository.findAll(false, null).isEmpty());
        Mockito.verify(jdbc, Mockito.times(3)).query(Mockito.contains("FROM platform_templates"),
                any(RowMapper.class), any(), any(), any(), any());
    }

    @Test
    void findAllPendingOnlySortsNewestSubmissionFirstWithSubmitter() {
        templateRows = List.of(templateCols("t1", null), templateCols("t2", null));
        groupedVersionRows = List.of(
                withTemplate(versionSummaryCols("v-pub", "PUBLISHED", 2), "t1"),
                withTemplate(versionSummaryCols("v-pend-1", "PENDING_APPROVAL", 3), "t1"),
                withTemplate(versionSummaryCols("v-pend-2", "PENDING_APPROVAL", 1), "t2"));
        pendingRows = List.of(
                pendingCols("v-pend-1", "user-1", LocalDateTime.of(2026, 1, 1, 9, 0)),
                pendingCols("v-pend-2", "user-1", LocalDateTime.of(2026, 1, 3, 9, 0)));

        var result = repository.findAll(false, "PENDING_APPROVAL");
        assertEquals(2, result.size());
        assertEquals("t2", result.get(0).id(), "newest submission first");
        assertEquals("t1", result.get(1).id());
        assertEquals("user-1", result.get(0).submittedById());
        assertEquals("Admin User", result.get(0).submittedBy(), "display name resolved once per user");
        assertEquals("2026-01-03T09:00", result.get(0).submittedAt());
        assertEquals(2, result.get(1).versionCount());
    }

    private static Map<String, Object> withTemplate(Map<String, Object> cols, String templateId) {
        Map<String, Object> copy = new LinkedHashMap<>(cols);
        copy.put("template_id", templateId);
        return copy;
    }

    private static Map<String, Object> pendingCols(String entityId, String proposedBy, LocalDateTime at) {
        Map<String, Object> cols = new LinkedHashMap<>();
        cols.put("entity_id", entityId);
        cols.put("proposed_by", proposedBy);
        cols.put("proposed_at", at);
        return cols;
    }

    private static Map<String, Object> usageCols(String templateId, int jobs, int active,
                                                 LocalDateTime lastUsed) {
        Map<String, Object> cols = new LinkedHashMap<>();
        cols.put("template_id", templateId);
        cols.put("job_count", jobs);
        cols.put("active_count", active);
        cols.put("last_used_at", lastUsed);
        return cols;
    }

    @Test
    void findAllQueriesUsageOnceForTheWholePageAndMapsItPerTemplate() {
        templateRows = List.of(templateCols("t1", null), templateCols("t2", null));
        groupedVersionRows = List.of(withTemplate(versionSummaryCols("v1", "DRAFT", 1), "t1"));
        usageRows = List.of(
                usageCols("t1", 3, 2, LocalDateTime.of(2026, 2, 1, 8, 30)),
                usageCols("t2", 1, 0, LocalDateTime.of(2026, 1, 5, 9, 0)));

        var result = repository.findAll(false, null);

        assertEquals(2, result.size());
        assertEquals(3, result.get(0).usage().jobCount());
        assertEquals(2, result.get(0).usage().activeJobCount());
        assertTrue(result.get(0).usage().inUse(), "open jobs -> in use");
        assertEquals("2026-02-01T08:30", result.get(0).usage().lastUsedAt());
        assertEquals(1, result.get(1).usage().jobCount());
        assertFalse(result.get(1).usage().inUse(), "no open job -> not in use");
        Mockito.verify(jdbc, Mockito.times(1)).query(Mockito.contains("FROM platform_jobs"),
                any(RowCallbackHandler.class), any(Object[].class));
    }

    @Test
    void findAllBindsTheStatusAcrossBothAxesAndKeepsPendingCompatibility() {
        templateRows = List.of();

        repository.findAll(false, "DRAFT");
        Mockito.verify(jdbc).query(Mockito.contains("v.status = ?"), any(RowMapper.class),
                eq(false), eq(true), eq("DRAFT"), eq("DRAFT"));

        repository.findAll(false, "PENDING_APPROVAL");
        Mockito.verify(jdbc).query(Mockito.contains("v.status = ?"), any(RowMapper.class),
                eq(false), eq(true), eq("PENDING_APPROVAL"), eq("PENDING_APPROVAL"));

        repository.findAll(true, null);
        Mockito.verify(jdbc).query(Mockito.contains("v.status = ?"), any(RowMapper.class),
                eq(true), eq(false), eq(""), eq(""));
    }

    @Test
    void pendingSubmitterFallsBackToEmailAndBlankProposerToNull() {
        templateRows = List.of(templateCols("t1", null), templateCols("t2", null));
        groupedVersionRows = List.of(
                withTemplate(versionSummaryCols("v-pend-1", "PENDING_APPROVAL", 1), "t1"),
                withTemplate(versionSummaryCols("v-pend-2", "PENDING_APPROVAL", 1), "t2"));
        userRow = Map.of("col1", " ", "col2", "admin@x.test");
        pendingRows = List.of(
                pendingCols("v-pend-1", "user-9", LocalDateTime.of(2026, 1, 1, 9, 0)),
                pendingCols("v-pend-2", " ", LocalDateTime.of(2026, 1, 2, 9, 0)));

        var result = repository.findAll(false, "PENDING_APPROVAL");
        assertEquals("t2", result.get(0).id(), "newer submission sorts first");
        assertTrue(result.get(0).submittedById().isBlank(), "blank proposer id passes through");
        assertNull(result.get(0).submittedBy(), "blank proposer resolves to no display name");
        assertEquals("2026-01-02T09:00", result.get(0).submittedAt());
        assertEquals("admin@x.test", result.get(1).submittedBy(), "blank display name falls back to email");
    }

    @Test
    void findByIdEmptyVersionAndCurrentVersionResolution() {
        templateRows = List.of();
        assertTrue(repository.findById("ghost").isEmpty());

        templateRows = List.of(templateCols("t1", "v-pub"));
        versionSummaryRows = List.of(
                versionSummaryCols("v-draft", "DRAFT", 3),
                versionSummaryCols("v-pub", "PUBLISHED", 2));
        versionRows = List.of(versionCols("v-pub", "t1", "PUBLISHED"));
        itemRows = List.of();
        categoryRows = List.of();
        usageRows = List.of(usageCols("t1", 2, 2, LocalDateTime.of(2026, 3, 1, 10, 0)));

        var found = repository.findById("t1");
        assertTrue(found.isPresent());
        assertEquals(2, found.get().currentVersionNo(), "current published version number wins");
        assertEquals(2, found.get().versionCount());
        assertTrue(found.get().categories().isEmpty());
        assertEquals(2, found.get().usage().jobCount(), "detail usage comes from the same aggregate");
        assertTrue(found.get().usage().inUse());
    }

    @Test
    void findVersionEmptyAndLatestReads() {
        assertTrue(repository.findVersion("t1", "ghost").isEmpty());

        versionRows = List.of(versionCols("v9", "t1", "DRAFT"));
        var latest = repository.findLatestVersion("t1");
        assertTrue(latest.isPresent());
        assertEquals("v9", latest.get().id());

        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COALESCE(MAX(version_no), 0)"),
                eq(Integer.class), eq("t1"))).thenReturn(7);
        assertEquals(7, repository.latestVersionNo("t1"));

        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COALESCE(MAX(version_no), 0)"),
                eq(Integer.class), eq("t-none"))).thenReturn(null);
        assertEquals(0, repository.latestVersionNo("t-none"), "null max reads as zero");
    }

    @Test
    void templateWritePaths() {
        repository.updateTemplate("t1", "Renamed", "Desc", Map.of());
        Mockito.verify(jdbc).update(Mockito.contains("UPDATE platform_templates"),
                eq("Renamed"), eq("Desc"), eq("t1"));
        Mockito.verify(translations).saveOverlays(eq("TEMPLATE"), eq("t1"), eq(Map.of()), eq("APPROVED"));

        repository.retireTemplate("t1", "actor-1");
        Mockito.verify(jdbc, Mockito.times(2)).update(Mockito.contains("SET status = 'RETIRED'"),
                eq("t1"));
        Mockito.verify(jdbc).update(Mockito.contains("UPDATE platform_change_requests"),
                eq("actor-1"), eq("t1"));
        Mockito.verify(jdbc).update(Mockito.contains("UPDATE platform_template_versions"),
                eq("t1"));

        repository.retirePriorPublishedVersions("t1", "v2");
        Mockito.verify(jdbc).update(Mockito.contains("status = 'PUBLISHED'"), eq("t1"), eq("v2"));

        repository.setCurrentPublishedVersion("t1", "v2");
        Mockito.verify(jdbc).update(Mockito.contains("current_published_version_id = ?"), eq("v2"), eq("t1"));

        repository.setTemplateStatus("t1", "ACTIVE");
        Mockito.verify(jdbc).update(Mockito.contains("SET status = ?"),
                eq("ACTIVE"), eq("t1"));
    }

    @Test
    void replaceCategoriesGuards() {
        ApiException blank = assertThrows(ApiException.class, () -> repository.replaceCategories("v1",
                List.of(new TemplateCategoryRequest(" ", true, 0))));
        assertEquals("TEMPLATE_CATEGORY_REQUIRED", blank.code());

        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_categories"),
                eq(Integer.class), eq("c1"))).thenReturn(1);
        ApiException duplicate = assertThrows(ApiException.class, () -> repository.replaceCategories("v1",
                List.of(new TemplateCategoryRequest("c1", true, 0), new TemplateCategoryRequest("c1", true, 1))));
        assertEquals("DUPLICATE_TEMPLATE_CATEGORY", duplicate.code());

        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_categories"),
                eq(Integer.class), eq("c-missing"))).thenReturn(0);
        ApiException missing = assertThrows(ApiException.class, () -> repository.replaceCategories("v1",
                List.of(new TemplateCategoryRequest("c-missing", true, 0))));
        assertEquals("TEMPLATE_CATEGORY_NOT_FOUND", missing.code());
    }

    @Test
    void replaceCategoriesEmptyClearsItemsAndHappyPathPrunes() {
        repository.replaceCategories("v1", List.of());
        Mockito.verify(jdbc).update(eq("DELETE FROM platform_template_categories WHERE template_version_id = ?"),
                eq("v1"));
        Mockito.verify(jdbc).update(eq("DELETE FROM platform_template_items WHERE template_version_id = ?"),
                eq("v1"));

        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_categories"),
                eq(Integer.class), eq("c1"))).thenReturn(1);
        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_categories"),
                eq(Integer.class), eq("c2"))).thenReturn(1);
        repository.replaceCategories("v1", List.of(
                new TemplateCategoryRequest("c1", null, null),
                new TemplateCategoryRequest("c2", false, 5)));
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_template_categories"),
                anyString(), eq("v1"), eq("c1"), eq(0), eq(true));
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_template_categories"),
                anyString(), eq("v1"), eq("c2"), eq(5), eq(false));
        org.mockito.ArgumentCaptor<Object> pruneArgs = org.mockito.ArgumentCaptor.forClass(Object.class);
        Mockito.verify(jdbc).update(Mockito.contains("category_id NOT IN (?,?)"),
                pruneArgs.capture(), pruneArgs.capture(), pruneArgs.capture());
        assertTrue(pruneArgs.getAllValues().containsAll(List.of("v1", "c1", "c2")),
                "prune keeps this version's linked categories: " + pruneArgs.getAllValues());
    }

    @Test
    void replaceItemsGuards() {
        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_template_categories"),
                eq(Integer.class), eq("v1"), eq("cat-1"))).thenReturn(1);

        ApiException duplicate = assertThrows(ApiException.class, () -> repository.replaceItems("v1", List.of(
                new TemplateItemRequest("cat-1", "iv-known", true, 0),
                new TemplateItemRequest("cat-1", "iv-known", true, 1))));
        assertEquals("DUPLICATE_TEMPLATE_ITEM", duplicate.code());

        ApiException noCategory = assertThrows(ApiException.class, () -> repository.replaceItems("v1", List.of(
                new TemplateItemRequest(" ", "iv-known", true, 0))));
        assertEquals("TEMPLATE_ITEM_CATEGORY_REQUIRED", noCategory.code());

        ApiException unknownVersion = assertThrows(ApiException.class, () -> repository.replaceItems("v1", List.of(
                new TemplateItemRequest("cat-1", "iv-ghost", true, 0))));
        assertEquals("ITEM_VERSION_NOT_FOUND", unknownVersion.code());

        ApiException mismatch = assertThrows(ApiException.class, () -> repository.replaceItems("v1", List.of(
                new TemplateItemRequest("cat-other", "iv-known", true, 0))));
        assertEquals("ITEM_CATEGORY_MISMATCH", mismatch.code());

        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_template_categories"),
                eq(Integer.class), eq("v1"), eq("cat-1"))).thenReturn(0);
        ApiException unlinked = assertThrows(ApiException.class, () -> repository.replaceItems("v1", List.of(
                new TemplateItemRequest("cat-1", "iv-known", true, 0))));
        assertEquals("TEMPLATE_CATEGORY_NOT_LINKED", unlinked.code());
    }

    @Test
    void replaceItemsRejectsBlankRowsInsteadOfSilentlyDroppingThem() {
        ApiException blank = assertThrows(ApiException.class, () -> repository.replaceItems("v1",
                List.of(new TemplateItemRequest("cat-1", " ", true, null))));

        assertEquals("TEMPLATE_ITEMS_INVALID", blank.code());
        assertEquals("TEMPLATE_ITEM_VERSION_REQUIRED", blank.issues().get(0).code());
        assertEquals("itemVersionId", blank.issues().get(0).field());
        Mockito.verify(jdbc, Mockito.never())
                .update(Mockito.contains("DELETE FROM platform_template_items"),
                        Mockito.any(Object[].class));
    }

    @Test
    void replaceItemsKeepsRequestOrderAsDefaultSortOrder() {
        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_template_categories"),
                eq(Integer.class), eq("v1"), eq("cat-1"))).thenReturn(1);

        repository.replaceItems("v1", List.of(
                new TemplateItemRequest("cat-1", "iv-known", null, null),
                new TemplateItemRequest("cat-1", "iv-other", true, null)));

        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_template_items"),
                anyString(), eq("v1"), eq("iv-known"), eq("cat-1"), eq(0), eq(true));
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_template_items"),
                anyString(), eq("v1"), eq("iv-other"), eq("cat-1"), eq(1), eq(true));
    }

    @Test
    void copyItemsCopiesCategoriesThenItems() {
        copyCategoryRows = List.of(Map.of("category_id", "c1", "sort_order", 2, "included", true));
        copyItemRows = List.of(Map.of("id", "ti-old", "item_version_id", "iv1",
                "category_id", "c1", "sort_order", 7, "included", false));

        repository.copyItems("v-from", "v-to");

        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_template_categories"),
                anyString(), eq("v-to"), eq("c1"), eq(2), eq(true));
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_template_items"),
                anyString(), eq("v-to"), eq("iv1"), eq("c1"), eq(7), eq(false));
    }

    @Test
    void changeRequestLifecycleWrites() {
        String id = repository.createPendingChangeRequest("TEMPLATE_VERSION", "v1", "PUBLISH", "{}", "user-1");
        assertFalse(id.isBlank());
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_change_requests"),
                eq(id), eq("TEMPLATE_VERSION"), eq("v1"), eq("PUBLISH"), eq("{}"), eq("user-1"));

        repository.approveChangeRequest("cr-1", "actor-1");
        Mockito.verify(jdbc).update(Mockito.contains("status = 'APPROVED'"), eq("actor-1"), eq("cr-1"));

        repository.rejectChangeRequest("cr-1", "actor-1", "no");
        Mockito.verify(jdbc).update(Mockito.contains("status = 'REJECTED'"), eq("actor-1"), eq("no"), eq("cr-1"));
    }

    @Test
    void categoriesGroupItemsAndCountIncluded() {
        Map<String, Object> item = new LinkedHashMap<>();
        item.put("id", "ti1");
        item.put("item_version_id", "iv1");
        item.put("label", "Brake");
        item.put("item_id", "i1");
        item.put("stable_code", "BRK-01");
        item.put("item_status", "PUBLISHED");
        item.put("category_id", "c1");
        item.put("sort_order", 0);
        item.put("included", true);
        itemRows = List.of(item);

        Map<String, Object> category = new LinkedHashMap<>();
        category.put("category_id", "c1");
        category.put("sort_order", 1);
        category.put("included", true);
        category.put("category_code", "BRK");
        category.put("category_name", null);
        category.put("item_count", 3);
        categoryRows = List.of(category);

        var categories = repository.categories("v1");
        assertEquals(1, categories.size());
        assertEquals(1, categories.get(0).includedCount());
        assertEquals(3, categories.get(0).itemCount());
        assertEquals(1, categories.get(0).items().size());
        Mockito.verify(translations).view(eq("CATEGORY"), eq("c1"), eq(Map.of("name", "")));
    }
}
