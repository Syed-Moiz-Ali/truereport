package com.truereport.technician;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.security.PiiCipher;
import com.truereport.technician.TechnicianStore.ItemRow;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;

/**
 * C2-01: the technician item read path prefers {@code platform_item_version_result_options}
 * over the version JSON column and keeps the JSON fallback (dual-read until C7).
 * JdbcTemplate is doubled; the items query returns canned rows and the relational
 * query drives the real mapper.
 */
class TechnicianStoreResultOptionsTest {

    private JdbcTemplate jdbc;
    private TechnicianStore store;
    private List<ItemRow> items;
    private List<String[]> optionRows;

    private static ItemRow itemRow(String versionId, String resultOptionsJson) {
        return new ItemRow(versionId, "item-1", "ITEM-1", "cat-1", "CAT", "Category", "الفئة",
                1, 1, "Label", "العنوان", "Instruction", "", "", "", null, null,
                false, false, false, "OPTIONAL", resultOptionsJson, "{}", "[]", "tpl-v1");
    }

    private static ResultSet optionRs(String versionId, String code) throws SQLException {
        ResultSet rs = Mockito.mock(ResultSet.class);
        Mockito.when(rs.getString(1)).thenReturn(versionId);
        Mockito.when(rs.getString(2)).thenReturn(code);
        return rs;
    }

    @BeforeEach
    @SuppressWarnings("unchecked")
    void setUp() {
        jdbc = Mockito.mock(JdbcTemplate.class);
        items = List.of();
        optionRows = List.of();
        Mockito.when(jdbc.query(anyString(), any(RowMapper.class), any(Object[].class)))
                .thenAnswer(invocation -> {
                    String sql = invocation.getArgument(0);
                    RowMapper<Object> mapper = invocation.getArgument(1);
                    if (sql.contains("platform_item_version_result_options")) {
                        List<Object> mapped = new ArrayList<>();
                        for (String[] row : optionRows) {
                            mapped.add(mapper.mapRow(optionRs(row[0], row[1]), 0));
                        }
                        return mapped;
                    }
                    return items;
                });
        store = new TechnicianStore(jdbc, Mockito.mock(PiiCipher.class), new ObjectMapper());
    }

    @Test
    void itemsPreferRelationalResultOptions() {
        items = List.of(itemRow("v1", "[\"ATTENTION_RECOMMENDED\"]"));
        optionRows = List.of(new String[]{"v1", "DEFECT_FOUND"},
                new String[]{"v1", "NO_ISSUE_OBSERVED"});

        assertEquals("[\"DEFECT_FOUND\",\"NO_ISSUE_OBSERVED\"]",
                store.items("tpl-v1").get(0).resultOptionsJson());
    }

    @Test
    void itemsKeepJsonWhenRelationalMissing() {
        items = List.of(itemRow("v1", "[\"ATTENTION_RECOMMENDED\"]"));

        assertEquals("[\"ATTENTION_RECOMMENDED\"]",
                store.items("tpl-v1").get(0).resultOptionsJson());
    }

    @Test
    void itemsFallBackPerVersionWhenOnlyOneHasRelationalRows() {
        items = List.of(itemRow("v1", "[\"ATTENTION_RECOMMENDED\"]"),
                itemRow("v2", "[\"DEFECT_FOUND\"]"));
        optionRows = List.<String[]>of(new String[]{"v1", "NO_ISSUE_OBSERVED"});

        List<ItemRow> result = store.items("tpl-v1");
        assertEquals("[\"NO_ISSUE_OBSERVED\"]", result.get(0).resultOptionsJson());
        assertEquals("[\"DEFECT_FOUND\"]", result.get(1).resultOptionsJson());
    }

    @Test
    void itemsSkipRelationalQueryWhenTemplateHasNoItems() {
        assertTrue(store.items("tpl-v1").isEmpty());
        Mockito.verify(jdbc, Mockito.never()).query(
                Mockito.contains("platform_item_version_result_options"),
                any(RowMapper.class), any(Object[].class));
    }
}
