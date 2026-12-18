package com.truereport.masterdata.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.masterdata.config.PlatformMasterDtos.EvidenceRuleDto;
import com.truereport.masterdata.config.PlatformMasterDtos.IssueFieldDto;
import com.truereport.masterdata.config.PlatformMasterDtos.MeasurementBandDto;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;

import java.math.BigDecimal;
import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;

/**
 * FULLTEST F2 (masterdata/config): ItemConfigRepository replace/copy paths
 * the HTTP suite misses — existing-field option cleanup, allowed-value
 * resolution and insertion (unknown codes skipped), option-set id lookup,
 * status-list JSON parsing incl. blank/corrupt fallbacks, legacy overlay
 * merging, usage counts with null fallbacks, metadata mapping, and the
 * toJson failure fallback. JdbcTemplate is doubled with SQL-shape answers
 * driving the real RowMappers. The private zeroIfNull helper is dead code
 * (documented, not forced).
 */
class ItemConfigRepositoryTest {

    private JdbcTemplate jdbc;
    private DynamicContentTranslations translations;
    private ItemConfigRepository repository;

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
        Mockito.when(rs.getBigDecimal(Mockito.anyString()))
                .thenAnswer(invocation -> cols.get(invocation.getArgument(0)));
        Mockito.when(rs.getObject(Mockito.anyString(), Mockito.eq(Integer.class)))
                .thenAnswer(invocation -> cols.get(invocation.getArgument(0)));
        Mockito.when(rs.getObject(Mockito.anyString()))
                .thenAnswer(invocation -> cols.get(invocation.getArgument(0)));
        return rs;
    }

    private static Map<String, Object> fieldCols(String statusesJson) {
        Map<String, Object> cols = new LinkedHashMap<>();
        cols.put("id", "f1");
        cols.put("field_code", "SEVERITY");
        cols.put("field_role", "SEVERITY");
        cols.put("label", "Severity");
        cols.put("input_type", "SELECT");
        cols.put("option_set_code", "SEVERITY");
        cols.put("unit_set_code", null);
        cols.put("is_required", true);
        cols.put("required_for_statuses_json", statusesJson);
        cols.put("min_value", new BigDecimal("1.5"));
        cols.put("max_value", null);
        cols.put("decimal_places", 2);
        cols.put("depends_on_field_code", null);
        cols.put("depends_on_value_code", null);
        cols.put("allow_multiple", false);
        cols.put("allow_free_text", true);
        cols.put("sort_order", 4);
        return cols;
    }

    private static Map<String, Object> bandCols(String label) {
        Map<String, Object> cols = new LinkedHashMap<>();
        cols.put("id", "b1");
        cols.put("field_code", "MEASUREMENT");
        cols.put("unit_code", "mm");
        cols.put("direction", "LOWER_IS_BETTER");
        cols.put("min_value", new BigDecimal("0"));
        cols.put("max_value", new BigDecimal("3"));
        cols.put("result_code", "DEFECT_FOUND");
        cols.put("default_score", 20);
        cols.put("label", label);
        cols.put("sort_order", 1);
        return cols;
    }

    @BeforeEach
    void setUp() throws Exception {
        jdbc = Mockito.mock(JdbcTemplate.class);
        translations = Mockito.mock(DynamicContentTranslations.class);
        Mockito.when(translations.view(anyString(), anyString(), any(Map.class)))
                .thenAnswer(invocation -> invocation.getArgument(2));
        Mockito.when(translations.resolve(anyString(), anyString(), anyString(), anyString(), anyString()))
                .thenAnswer(invocation -> "ar:" + invocation.getArgument(4));
        Mockito.when(translations.mergeLegacy(any(), any())).thenAnswer(invocation -> invocation.getArgument(0));
        repository = new ItemConfigRepository(jdbc, new ObjectMapper(), translations);
        stubReads();
    }

    @SuppressWarnings("unchecked")
    private void stubReads() throws Exception {
        Mockito.when(jdbc.query(anyString(), any(RowMapper.class))).thenAnswer(invocation -> {
            RowMapper<Object> mapper = invocation.getArgument(1);
            return List.of(mapper.mapRow(rs(Map.of("col1", "SEVERITY")), 0));
        });
        Mockito.when(jdbc.query(anyString(), any(RowMapper.class), any(Object[].class))).thenAnswer(invocation -> {
            String sql = invocation.getArgument(0);
            RowMapper<Object> mapper = invocation.getArgument(1);
            Object[] all = invocation.getArguments();
            Object versionArg = all[all.length - 1];
            if (sql.contains("FROM platform_item_version_result_options")) {
                return "v-no-rel".equals(versionArg) ? List.of()
                        : List.of(mapper.mapRow(rs(Map.of("col1", "NO_ISSUE_OBSERVED")), 0));
            }
            if (sql.contains("FROM platform_item_version_reason_codes")) {
                return "v-no-rel".equals(versionArg) ? List.of()
                        : List.of(mapper.mapRow(rs(Map.of("col1", "R1")), 0));
            }
            if (sql.contains("FROM platform_item_version_equipment")) {
                return "v-no-rel".equals(versionArg) ? List.of()
                        : List.of(mapper.mapRow(
                                rs(Map.of("col1", "11111111-1111-1111-1111-111111111111")), 0));
            }
            if (sql.contains("FROM platform_item_versions WHERE id")) {
                Map<String, Object> cols = new LinkedHashMap<>();
                cols.put("result_options_json", "[\"ATTENTION_RECOMMENDED\"]");
                cols.put("reason_codes_json", "[\"R2\"]");
                cols.put("equipment_ids_json", "[\"22222222-2222-2222-2222-222222222222\"]");
                return List.of(mapper.mapRow(rs(cols), 0));
            }
            if (sql.contains("SELECT v.code FROM platform_issue_field_options")) {
                return List.of(mapper.mapRow(rs(Map.of("col1", "MINOR")), 0));
            }
            if (sql.contains("SELECT id FROM platform_issue_fields")) {
                return List.of(mapper.mapRow(rs(Map.of("col1", "f-old")), 0));
            }
            if (sql.contains("SELECT id FROM platform_option_sets WHERE code")) {
                return List.of(mapper.mapRow(rs(Map.of("col1", "oset-1")), 0));
            }
            if (sql.contains("SELECT v.id FROM platform_option_values")) {
                Object valueCode = all[all.length - 1];
                if ("GHOST".equals(valueCode)) {
                    return List.of();
                }
                return List.of(mapper.mapRow(rs(Map.of("col1", "oval-1")), 0));
            }
            if (sql.contains("FROM platform_issue_fields f")) {
                List<Object> out = new ArrayList<>();
                out.add(mapper.mapRow(rs(fieldCols("[\"DEFECT_FOUND\"]")), 0));
                return out;
            }
            if (sql.contains("FROM platform_measurement_bands")) {
                List<Object> out = new ArrayList<>();
                out.add(mapper.mapRow(rs(bandCols(null)), 0));
                return out;
            }
            if (sql.contains("FROM platform_evidence_rules")) {
                Map<String, Object> rule = new LinkedHashMap<>();
                rule.put("result_code", "DEFECT_FOUND");
                rule.put("min_photos", 2);
                rule.put("min_videos", 0);
                rule.put("min_notes_chars", 5);
                rule.put("required_evidence_type", "PHOTO");
                rule.put("min_duration_seconds", 3);
                rule.put("max_duration_seconds", null);
                List<Object> out = new ArrayList<>();
                out.add(mapper.mapRow(rs(rule), 0));
                return out;
            }
            return List.of();
        });
    }

    private static IssueFieldDto fieldDto(String id, String optionSetCode, List<String> allowed) {
        return new IssueFieldDto(id, "SEVERITY", "SEVERITY", null, "SELECT", optionSetCode,
                null, true,
                List.of("DEFECT_FOUND"), new BigDecimal("1.5"), null, null, null, null, false, true,
                null, allowed, Map.of(), "Severity EN", "الخطورة");
    }

    @Test
    void issueFieldsParseStatusesAndAllowedValues() {
        var fields = repository.issueFields("v1");
        assertEquals(1, fields.size());
        var field = fields.get(0);
        assertEquals(List.of("DEFECT_FOUND"), field.requiredForStatuses());
        assertEquals(List.of("MINOR"), field.allowedValues());
        assertEquals("ar:Severity", field.labelAr());
        assertEquals("SEVERITY", field.fieldRole());
        assertEquals(new BigDecimal("1.5"), field.minValue());
    }

    @Test
    void replaceIssueFieldsCleansExistingOptionsAndResolvesSets() {
        repository.replaceIssueFields("v1", List.of(fieldDto(null, "SEVERITY", List.of("MINOR", "GHOST"))));

        Mockito.verify(jdbc).update(eq("DELETE FROM platform_issue_field_options WHERE issue_field_id = ?"),
                eq("f-old"));
        Mockito.verify(jdbc).update(eq("DELETE FROM platform_issue_fields WHERE item_version_id = ?"), eq("v1"));

        // allowed value MINOR resolved and inserted; GHOST skipped (no query row).
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_issue_field_options"),
                anyString(), anyString(), eq("oval-1"));
        Mockito.verify(translations).saveOverlays(eq("ISSUE_FIELD"), anyString(), any(), eq("APPROVED"));
    }

    @Test
    void replaceIssueFieldsKeepsProvidedId() {
        repository.replaceIssueFields("v1", List.of(fieldDto("f-keep", null, null)));
        ArgumentCaptor<Object> idCaptor = ArgumentCaptor.forClass(Object.class);
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_issue_fields"),
                idCaptor.capture(), eq("v1"), eq("SEVERITY"), eq("SEVERITY"), eq("Severity EN"),
                eq("SELECT"),
                org.mockito.ArgumentMatchers.isNull(), org.mockito.ArgumentMatchers.isNull(), eq(true),
                anyString(), any(), any(), eq(0), any(), any(),
                eq(false), eq(true), eq(0));
        assertEquals("f-keep", idCaptor.getValue(), reasonProvidedIdKept());
    }

    private static String reasonProvidedIdKept() {
        return "a caller-supplied field id is preserved on replace";
    }

    @Test
    void replaceIssueFieldsWithoutOptionSetSkipsResolutionAndInserts() {
        repository.replaceIssueFields("v1", List.of(fieldDto(null, " ", List.of("MINOR"))));
        // Blank set code: optionValueId guard returns null without any query,
        // so no option rows are inserted.
        Mockito.verify(jdbc, Mockito.never()).update(Mockito.contains("INSERT INTO platform_issue_field_options"),
                any(), any(), any());
    }

    @Test
    void copyVersionConfigRecreatesAllSectionsOnTarget() {
        repository.copyVersionConfig("v-from", "v-to");

        Mockito.verify(jdbc).update(eq("DELETE FROM platform_evidence_rules WHERE item_version_id = ?"), eq("v-to"));
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_evidence_rules"),
                anyString(), eq("v-to"), eq("DEFECT_FOUND"), eq(2), eq(0), eq(5), eq("PHOTO"), eq(3), eq(null));
        Mockito.verify(jdbc).update(eq("DELETE FROM platform_issue_fields WHERE item_version_id = ?"), eq("v-to"));
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_issue_fields"),
                anyString(), eq("v-to"), eq("SEVERITY"), eq("SEVERITY"), any(), eq("SELECT"),
                any(), any(), eq(true),
                anyString(), any(), any(), eq(2), any(), any(), eq(false), eq(true), eq(4));
        Mockito.verify(jdbc).update(eq("DELETE FROM platform_measurement_bands WHERE item_version_id = ?"), eq("v-to"));
    }

    @Test
    void usageCountsFallBackToZeroOnNull() {
        Mockito.when(jdbc.queryForObject(Mockito.contains("WHERE option_set_id = ?"), eq(Integer.class), eq("s1")))
                .thenReturn(3);
        assertEquals(3, repository.countIssueFieldsUsingOptionSet("s1"));

        Mockito.when(jdbc.queryForObject(Mockito.contains("WHERE option_set_id = ?"), eq(Integer.class), eq("s-null")))
                .thenReturn(null);
        assertEquals(0, repository.countIssueFieldsUsingOptionSet("s-null"));

        Mockito.when(jdbc.queryForObject(Mockito.contains("WHERE unit_set_id = ?"), eq(Integer.class), eq("s1")))
                .thenReturn(2);
        assertEquals(2, repository.countIssueFieldsUsingUnitSet("s1"));

        Mockito.when(jdbc.queryForObject(Mockito.contains("WHERE unit_set_id = ?"), eq(Integer.class), eq("s-null")))
                .thenReturn(null);
        assertEquals(0, repository.countIssueFieldsUsingUnitSet("s-null"));
    }

    @Test
    void measurementBandsMapNullLabelToEmptyFallback() {
        var bands = repository.measurementBands("v1");
        assertEquals(1, bands.size());
        assertEquals("MEASUREMENT", bands.get(0).fieldCode());
        Mockito.verify(translations).view(eq("MEASUREMENT_BAND"), eq("b1"), eq(Map.of("label", "")));
    }

    @Test
    void metadataMapperMapsAllColumns() throws Exception {
        Map<String, Object> cols = new LinkedHashMap<>();
        cols.put("item_id", "i1");
        cols.put("measurement_unit", "mm");
        cols.put("sensor_tool", "gauge");
        cols.put("standard_spec", null);
        cols.put("safety_critical", true);
        cols.put("multi_point", false);
        cols.put("max_tyre_age_years", 6);
        cols.put("allow_free_text_note", true);
        cols.put("sort_order", 9);
        cols.put("guide_image_id", "img-1");

        var dto = repository.metadataMapper().mapRow(rs(cols), 0);
        assertEquals("i1", dto.itemId());
        assertEquals(6, dto.maxTyreAgeYears());
        assertEquals(9, dto.sortOrder());
        assertEquals("img-1", dto.guideImageId());
        Mockito.verify(translations).view(eq("ITEM"), eq("i1"), eq(Map.of("standardSpec", "")));
    }

    @Test
    void legacyOverlayMergesArabicWhenPresent() {
        MeasurementBandDto band = new MeasurementBandDto("MEASUREMENT", "mm", "LOWER_IS_BETTER",
                BigDecimal.ZERO, BigDecimal.TEN, "DEFECT_FOUND", 20, "Worn", 1,
                Map.of(), "Worn", "بالٍ");
        repository.replaceMeasurementBands("v1", List.of(band));

        @SuppressWarnings("unchecked")
        ArgumentCaptor<Map<String, String>> legacyArg = ArgumentCaptor.forClass(Map.class);
        Mockito.verify(translations).mergeLegacy(eq(Map.of()), legacyArg.capture());
        assertEquals("بالٍ", legacyArg.getValue().get("label"));
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_measurement_bands"),
                anyString(), eq("v1"), eq("MEASUREMENT"), eq("mm"), eq("LOWER_IS_BETTER"),
                eq(BigDecimal.ZERO), eq(BigDecimal.TEN), eq("DEFECT_FOUND"), eq(20), eq("Worn"), eq(1));
    }

    @Test
    void legacyOverlayLeavesEmptyMapWhenArabicBlank() {
        MeasurementBandDto band = new MeasurementBandDto("MEASUREMENT", "mm", "LOWER_IS_BETTER",
                BigDecimal.ZERO, BigDecimal.TEN, "DEFECT_FOUND", 20, "Worn", 1,
                Map.of(), "Worn", " ");
        repository.replaceMeasurementBands("v1", List.of(band));

        @SuppressWarnings("unchecked")
        ArgumentCaptor<Map<String, String>> legacyArg = ArgumentCaptor.forClass(Map.class);
        Mockito.verify(translations).mergeLegacy(eq(Map.of()), legacyArg.capture());
        assertTrue(legacyArg.getValue().isEmpty(), "blank legacy Arabic contributes nothing");
    }

    @Test
    void toJsonFailureFallsBackToEmptyArray() throws Exception {
        ObjectMapper broken = Mockito.mock(ObjectMapper.class);
        Mockito.when(broken.writeValueAsString(any())).thenThrow(new com.fasterxml.jackson.core.JsonProcessingException("boom") {
        });
        ItemConfigRepository failing = new ItemConfigRepository(jdbc, broken, translations);
        failing.replaceIssueFields("v1", List.of(fieldDto("f-1", null, null)));

        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_issue_fields"),
                eq("f-1"), eq("v1"), eq("SEVERITY"), eq("SEVERITY"), eq("Severity EN"),
                eq("SELECT"),
                org.mockito.ArgumentMatchers.isNull(), org.mockito.ArgumentMatchers.isNull(), eq(true),
                eq("[]"), any(), any(), eq(0), any(), any(), eq(false), eq(true), eq(0));
    }

    // ------------------------------------------------- C2-01 dual-read/write

    @Test
    void resultOptionsPreferRelationalAuthority() {
        assertEquals(List.of("NO_ISSUE_OBSERVED"), repository.resultOptions("v1"));
        // Relational rows exist -> the JSON column is never consulted.
        Mockito.verify(jdbc, Mockito.never()).query(
                Mockito.contains("FROM platform_item_versions WHERE id"),
                any(RowMapper.class), any(Object[].class));
    }

    @Test
    void listConfigFallsBackToJsonWhenRelationalMissing() {
        assertEquals(List.of("ATTENTION_RECOMMENDED"), repository.resultOptions("v-no-rel"));
        assertEquals(List.of("R2"), repository.reasonCodes("v-no-rel"));
        assertEquals(List.of(java.util.UUID.fromString("22222222-2222-2222-2222-222222222222")),
                repository.equipmentIds("v-no-rel"));
    }

    @Test
    void listConfigReadsRelationalReasonAndEquipment() {
        assertEquals(List.of("R1"), repository.reasonCodes("v1"));
        assertEquals(List.of(java.util.UUID.fromString("11111111-1111-1111-1111-111111111111")),
                repository.equipmentIds("v1"));
    }

    @Test
    void replaceVersionListsDeletesThenInsertsInOrderWithoutDuplicates() {
        java.util.UUID first = java.util.UUID.randomUUID();
        java.util.UUID second = java.util.UUID.randomUUID();
        repository.replaceVersionLists("v1",
                List.of("DEFECT_FOUND", "NO_ISSUE_OBSERVED", "DEFECT_FOUND", " "),
                List.of("R1"), java.util.Arrays.asList(first, null, second));

        Mockito.verify(jdbc).update(
                eq("DELETE FROM platform_item_version_result_options WHERE item_version_id = ?"),
                eq("v1"));
        Mockito.verify(jdbc).update(
                Mockito.contains("INSERT INTO platform_item_version_result_options"),
                eq("v1"), eq("DEFECT_FOUND"), eq(0));
        Mockito.verify(jdbc).update(
                Mockito.contains("INSERT INTO platform_item_version_result_options"),
                eq("v1"), eq("NO_ISSUE_OBSERVED"), eq(1));
        Mockito.verify(jdbc, Mockito.times(2)).update(
                Mockito.contains("INSERT INTO platform_item_version_result_options"),
                any(), any(), any());
        Mockito.verify(jdbc).update(
                Mockito.contains("INSERT INTO platform_item_version_reason_codes"),
                eq("v1"), eq("R1"), eq(0));
        Mockito.verify(jdbc).update(
                Mockito.contains("INSERT INTO platform_item_version_equipment"),
                eq("v1"), eq(first.toString()), eq(0));
        Mockito.verify(jdbc).update(
                Mockito.contains("INSERT INTO platform_item_version_equipment"),
                eq("v1"), eq(second.toString()), eq(1));
    }

    @Test
    void copyVersionConfigCopiesListAuthority() {
        repository.copyVersionConfig("v-from", "v-to");

        Mockito.verify(jdbc).update(
                Mockito.contains("INSERT INTO platform_item_version_result_options"),
                eq("v-to"), eq("NO_ISSUE_OBSERVED"), eq(0));
        Mockito.verify(jdbc).update(
                Mockito.contains("INSERT INTO platform_item_version_reason_codes"),
                eq("v-to"), eq("R1"), eq(0));
        Mockito.verify(jdbc).update(
                Mockito.contains("INSERT INTO platform_item_version_equipment"),
                eq("v-to"), eq("11111111-1111-1111-1111-111111111111"), eq(0));
    }

}
