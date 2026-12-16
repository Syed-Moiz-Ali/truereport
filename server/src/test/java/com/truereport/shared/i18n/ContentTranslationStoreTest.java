package com.truereport.shared.i18n;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;

import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;

/**
 * FULLTEST F2 (shared/i18n): ContentTranslationStore survivors — JobProgress
 * arithmetic, distinctLanguages, findMany empty guards and findManyForLang
 * dedupe, countReview incl. CONTENT-scope SQL and null counts, summary
 * delegate, jobProgress state bucketing, reviewedUiMessages, status counts,
 * safety-count delegate, canonical/machine stale marks, machinePendingIds
 * guards, and deleteAll. JdbcTemplate is doubled.
 */
class ContentTranslationStoreTest {

    private JdbcTemplate jdbc;
    private ContentTranslationStore store;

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
        return rs;
    }

    private static Map<String, Object> rowCols(String entityId, String lang, String body) {
        Map<String, Object> cols = new java.util.LinkedHashMap<>();
        cols.put("entity_id", entityId);
        cols.put("field_name", "label");
        cols.put("lang", lang);
        cols.put("body", body);
        cols.put("origin", "MACHINE");
        cols.put("status", "PENDING_REVIEW");
        cols.put("source_lang", "en");
        cols.put("source_hash", "h1");
        cols.put("provider", "fake");
        cols.put("col1", entityId);
        cols.put("col2", body);
        cols.put("status_state", "PENDING_REVIEW");
        cols.put("total", 4);
        return cols;
    }

    @BeforeEach
    @SuppressWarnings({"unchecked", "rawtypes"})
    void setUp() throws Exception {
        jdbc = Mockito.mock(JdbcTemplate.class);
        store = new ContentTranslationStore(jdbc);

        Mockito.when(jdbc.query(anyString(), any(RowMapper.class), any(Object[].class))).thenAnswer(invocation -> {
            String sql = invocation.getArgument(0);
            RowMapper<Object> mapper = invocation.getArgument(1);
            List<Map<String, Object>> rows;
            if (sql.contains("GROUP BY status")) {
                rows = List.of(rowCols("ignored", "es", "x"));
            } else if (sql.contains("entity_type = 'UI_MESSAGE'")) {
                rows = List.of(rowCols("ns.key", "es", "Hola"));
            } else {
                rows = List.of(
                        rowCols("i1", "es", "first"),
                        rowCols("i1", "es", "duplicate"),
                        rowCols("i1", "fr", "bonjour"),
                        rowCols("i2", "es", "segundo"));
            }
            List<Object> out = new ArrayList<>();
            for (Map<String, Object> cols : rows) {
                out.add(mapper.mapRow(rs(cols), 0));
            }
            return out;
        });
    }

    @Test
    void jobProgressArithmeticAndSelectedItem() {
        var progress = new ContentTranslationStore.JobProgress(2, 3, 10, 1);
        assertEquals(16, progress.total());
        assertEquals(5, progress.active());
        assertEquals(0, new ContentTranslationStore.JobProgress(0, 0, 0, 0).total());

        var selected = new ContentTranslationStore.SelectedItem("ITEM", "i1", "label");
        assertEquals("ITEM", selected.entityType());
        assertEquals("i1", selected.entityId());
        assertEquals("label", selected.field());
    }

    @Test
    void distinctLanguagesDelegates() {
        Mockito.when(jdbc.queryForList(Mockito.contains("SELECT DISTINCT lang"), eq(String.class)))
                .thenReturn(List.of("es", "fr"));
        assertEquals(List.of("es", "fr"), store.distinctLanguages());
    }

    @Test
    void findManyGuardsEmptyInputs() {
        assertTrue(store.findMany("ITEM", List.of(), List.of("label"), List.of("es")).isEmpty());
        assertTrue(store.findMany("ITEM", List.of("i1"), List.of(), List.of("es")).isEmpty());
        assertTrue(store.findMany("ITEM", List.of("i1"), List.of("label"), List.of()).isEmpty());
        Mockito.verify(jdbc, Mockito.never()).query(anyString(), any(RowMapper.class), any(Object[].class));
    }

    @Test
    void findManyForLangKeepsFirstRowPerEntityAndLanguage() {
        var byKey = store.findManyForLang("ITEM", List.of("i1", "i2"), "label", List.of("es", "fr"));
        assertEquals(3, byKey.size());
        assertEquals("first", byKey.get("i1|es").body(), "merge keeps the left row");
        assertEquals("bonjour", byKey.get("i1|fr").body());
        assertEquals("segundo", byKey.get("i2|es").body());
    }

    @Test
    void countReviewCountsAndScopesContent() {
        Mockito.when(jdbc.queryForObject(anyString(), eq(Integer.class), any(Object[].class)))
                .thenReturn(5);
        assertEquals(5, store.countReview("es", "PENDING_REVIEW", "ITEM"));

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        Mockito.verify(jdbc).queryForObject(sql.capture(), eq(Integer.class), any(Object[].class));
        assertTrue(sql.getValue().contains("entity_type = ?"), "single-type scope filters by type");

        Mockito.when(jdbc.queryForObject(anyString(), eq(Integer.class), any(Object[].class)))
                .thenReturn(null);
        assertEquals(0, store.countReview("es", "PENDING_REVIEW",
                ContentSourceCatalog.CONTENT_SCOPE), "null count reads as zero");
        ArgumentCaptor<String> scopedSql = ArgumentCaptor.forClass(String.class);
        Mockito.verify(jdbc, Mockito.times(2)).queryForObject(scopedSql.capture(), eq(Integer.class), any(Object[].class));
        assertTrue(scopedSql.getAllValues().get(1).contains("entity_type <> ?"),
                "CONTENT scope excludes UI_MESSAGE rows");
    }

    @Test
    void summaryDelegatesAndMapsStates() {
        var summary = store.summary("es");
        assertEquals(1, summary.size());
        assertEquals("PENDING_REVIEW", summary.get(0).state());
        assertEquals(4, summary.get(0).count());

        var scoped = store.summary("es", ContentSourceCatalog.CONTENT_SCOPE);
        assertEquals(1, scoped.size());
    }

    @Test
    @SuppressWarnings({"unchecked", "rawtypes"})
    void jobProgressBucketsKnownStatesOnly() {
        Mockito.when(jdbc.queryForList(anyString(), any(Object[].class))).thenReturn(List.of(
                Map.of("state", "PENDING", "total", 2),
                Map.of("state", "RUNNING", "total", 3),
                Map.of("state", "DONE", "total", 10),
                Map.of("state", "FAILED", "total", 1),
                Map.of("state", "SOMETHING_ELSE", "total", 99)));

        var progress = store.jobProgress("es", null);
        assertEquals(2, progress.pending());
        assertEquals(3, progress.running());
        assertEquals(10, progress.done());
        assertEquals(1, progress.failed());
        assertEquals(16, progress.total(), "unknown states are ignored");
        assertEquals(5, progress.active());
    }

    @Test
    void reviewedUiMessagesMapRows() {
        var rows = store.reviewedUiMessages("es");
        assertEquals(1, rows.size());
        assertEquals("ns.key", rows.get(0).entityId());
        assertEquals("Hola", rows.get(0).body());
    }

    @Test
    void countByStatusAndSafetyDelegate() {
        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM content_translation WHERE"),
                eq(Integer.class), eq("es"), eq("REVIEWED"))).thenReturn(9);
        assertEquals(9, store.countByStatus("es", "REVIEWED"));

        Mockito.when(jdbc.queryForObject(anyString(), eq(Integer.class), any(Object[].class)))
                .thenReturn(null);
        assertEquals(0, store.countByStatus("fr", "STALE"), "null count reads as zero");

        Mockito.when(jdbc.queryForObject(anyString(), eq(Integer.class), any(Object[].class)))
                .thenReturn(2);
        assertEquals(2, store.countByStatusSafety("es", "PENDING_REVIEW", true),
                "three-arg overload delegates with no entity filter");
    }

    @Test
    void staleMarksAndDeleteAllWriteThrough() {
        store.markCanonicalStale("ITEM", "i1", "label", "en");
        Mockito.verify(jdbc).update(Mockito.contains("SET status = 'STALE'"),
                eq("ITEM"), eq("i1"), eq("label"), eq("en"));

        Mockito.when(jdbc.update(anyString(), any(Object[].class))).thenReturn(4);
        assertEquals(4, store.markMachineStale("ITEM", "i1", "label", "es"));

        Mockito.when(jdbc.update(anyString(), any(Object[].class))).thenReturn(3);
        assertEquals(3, store.markStaleWhereSourceChanged("ITEM", "i1", "label", "new-hash"),
                "Q125: only rows whose source_hash differs from the new source are marked");
        Mockito.verify(jdbc).update(Mockito.contains("source_hash <> ?"),
                eq("ITEM"), eq("i1"), eq("label"), eq("new-hash"));

        store.deleteAll("ITEM", "i1");
        Mockito.verify(jdbc).update(Mockito.contains("DELETE FROM content_translation WHERE entity_type = ?"),
                eq("ITEM"), eq("i1"));
    }

    @Test
    void machinePendingIdsGuardsAndQuery() {
        assertTrue(store.machinePendingIds("ITEM", "es", null).isEmpty());
        assertTrue(store.machinePendingIds("ITEM", "es", List.of()).isEmpty());
        Mockito.verify(jdbc, Mockito.never()).query(anyString(), any(RowMapper.class), any(Object[].class));

        var ids = store.machinePendingIds("ITEM", "es", List.of("i1", "i2"));
        assertEquals(4, ids.size(), "stubbed mapper rows surface as ids via getString(1)");
    }
}
