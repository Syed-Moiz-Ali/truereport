package com.truereport.masterdata.config;

import com.truereport.localization.DynamicContentTranslations;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;

import java.sql.ResultSet;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;

/**
 * FULLTEST F2 (masterdata/config): OptionSetRepository mapping and write
 * paths the HTTP suite never reaches — findByCode, insert/update/retire
 * writes with overlay saves, tenant-owner lookup, value insert/update/retire, reorder by
 * id-or-code, replaceInUse delete-vs-update arms, in-use counts incl. the
 * null-count fallbacks, and DTO mapping defaults (null set_kind, blank
 * label keys, null name/label fallbacks). JdbcTemplate and ResultSet are
 * doubled; SQL-shape answers drive the real RowMappers.
 */
class OptionSetRepositoryTest {

    private JdbcTemplate jdbc;
    private DynamicContentTranslations translations;
    private OptionSetRepository repository;

    private static ResultSet rs(Map<String, Object> cols, Map<Integer, Object> byIndex) throws Exception {
        ResultSet rs = Mockito.mock(ResultSet.class);
        Mockito.when(rs.getString(Mockito.anyString())).thenAnswer(invocation -> {
            Object value = cols.get(invocation.getArgument(0));
            return value == null ? null : value.toString();
        });
        Mockito.when(rs.getString(Mockito.anyInt())).thenAnswer(invocation -> {
            Object value = byIndex.get(invocation.getArgument(0));
            return value == null ? null : value.toString();
        });
        Mockito.when(rs.getInt(Mockito.anyString()))
                .thenAnswer(invocation -> ((Number) cols.getOrDefault(invocation.getArgument(0), 0)).intValue());
        Mockito.when(rs.getBoolean(Mockito.anyString()))
                .thenAnswer(invocation -> (Boolean) cols.getOrDefault(invocation.getArgument(0), false));
        Mockito.when(rs.getBytes(Mockito.anyString()))
                .thenAnswer(invocation -> cols.get(invocation.getArgument(0)));
        return rs;
    }

    private static Map<String, Object> setCols(String id, String code, String name, String kind) {
        Map<String, Object> cols = new java.util.LinkedHashMap<>();
        cols.put("id", id);
        cols.put("code", code);
        cols.put("name", name);
        cols.put("status", "ACTIVE");
        cols.put("sort_order", 3);
        cols.put("set_kind", kind);
        cols.put("domain_key", "severity");
        cols.put("code_locked", false);
        return cols;
    }

    private static Map<String, Object> valueCols(String id, String code, String label, String labelKey) {
        Map<String, Object> cols = new java.util.LinkedHashMap<>();
        cols.put("id", id);
        cols.put("code", code);
        cols.put("label", label);
        cols.put("status", "ACTIVE");
        cols.put("sort_order", 1);
        cols.put("metadata_json", null);
        cols.put("label_key", labelKey);
        cols.put("option_set_code", "SEVERITY");
        return cols;
    }

    @BeforeEach
    @SuppressWarnings("unchecked")
    void setUp() throws Exception {
        jdbc = Mockito.mock(JdbcTemplate.class);
        translations = Mockito.mock(DynamicContentTranslations.class);
        Mockito.when(translations.view(anyString(), anyString(), any(Map.class)))
                .thenAnswer(invocation -> invocation.getArgument(2));
        Mockito.when(translations.resolve(anyString(), anyString(), anyString(), anyString(), anyString()))
                .thenAnswer(invocation -> "ar:" + invocation.getArgument(4));
        repository = new OptionSetRepository(jdbc, translations);
    }

    @SuppressWarnings("unchecked")
    private void stubQueries(List<Map<String, Object>> setRows, List<Map<String, Object>> valueRows) throws Exception {
        Mockito.when(jdbc.query(anyString(), any(RowMapper.class))).thenAnswer(invocation -> {
            String sql = invocation.getArgument(0);
            RowMapper<Object> mapper = invocation.getArgument(1);
            if (sql.contains("SELECT code FROM platform_option_sets")) {
                return List.of(mapper.mapRow(rs(Map.of(), Map.of(1, "SEVERITY")), 0));
            }
            List<Object> out = new java.util.ArrayList<>();
            for (Map<String, Object> cols : setRows) {
                out.add(mapper.mapRow(rs(cols, Map.of()), 0));
            }
            return out;
        });
        Mockito.when(jdbc.query(anyString(), any(RowMapper.class), any(Object[].class))).thenAnswer(invocation -> {
            String sql = invocation.getArgument(0);
            RowMapper<Object> mapper = invocation.getArgument(1);
            Object[] allArgs = invocation.getArguments();
            Object[] args = java.util.Arrays.copyOfRange(allArgs, 2, allArgs.length);
            if (sql.contains("SELECT issue_field_id")) {
                return List.of(mapper.mapRow(rs(Map.of(), Map.of(1, "field-1")), 0),
                        mapper.mapRow(rs(Map.of(), Map.of(1, "field-2")), 0));
            }
            if (sql.contains("platform_option_values")) {
                if (args.length > 0 && "ghost".equals(args[0])) {
                    return List.of();
                }
                List<Object> out = new java.util.ArrayList<>();
                for (Map<String, Object> cols : valueRows) {
                    out.add(mapper.mapRow(rs(cols, Map.of()), 0));
                }
                return out;
            }
            if (args.length > 0 && "ghost".equals(args[0])) {
                return List.of();
            }
            List<Object> out = new java.util.ArrayList<>();
            for (Map<String, Object> cols : setRows) {
                out.add(mapper.mapRow(rs(cols, Map.of()), 0));
            }
            return out;
        });
    }

    @Test
    void findAllMapsSetsWithKindDefaultAndEmbeddedValues() throws Exception {
        stubQueries(List.of(setCols("set-1", "SEVERITY", "Severity", null)),
                List.of(valueCols("v1", "MINOR", "Minor", null)));

        var sets = repository.findAll();
        assertEquals(1, sets.size());
        var set = sets.get(0);
        assertEquals("CHECKLIST", set.setKind(), "null set_kind defaults to CHECKLIST");
        assertEquals("READ_ONLY_ROLE", set.capabilities().lockedReason(),
                "repository mapping has no caller role");
        assertEquals(1, set.valuesCount());
        assertEquals("Minor", set.values().get(0).label());
        assertEquals("option.severity.minor", set.values().get(0).labelKey(),
                "blank label_key is generated deterministically");

        var codes = repository.optionSetCodes();
        assertEquals(java.util.Set.of("SEVERITY"), codes);
    }

    @Test
    void findByIdAndFindByCodeAndMissing() throws Exception {
        stubQueries(List.of(setCols("set-1", "SEVERITY", null, "ENUM")), List.of());

        var byId = repository.findById("set-1");
        assertTrue(byId.isPresent());
        assertEquals("", byId.get().translations().get("name"), "null name maps to empty fallback text");
        assertEquals("ENUM", byId.get().setKind());

        var byCode = repository.findByCode("SEVERITY");
        assertTrue(byCode.isPresent());
        assertEquals("set-1", byCode.get().id());

        assertTrue(repository.findById("ghost").isEmpty());
        assertTrue(repository.findByCode("ghost").isEmpty());
    }

    @Test
    void organisationOwnershipMapsFromBinaryAndBindsOnInsert() throws Exception {
        java.util.UUID organisation = java.util.UUID.fromString(
                "0198f0a0-0000-7000-8000-000000000001");
        Map<String, Object> cols = setCols("set-1", "TENANT_SET", "Tenant set", "BUSINESS");
        cols.put("organisation_id",
                com.truereport.shared.uuid.UuidBinaryConverter.toBytes(organisation));
        stubQueries(List.of(cols), List.of());

        var byId = repository.findById("set-1");
        assertTrue(byId.isPresent());
        assertEquals(organisation.toString(), byId.get().organisationId(),
                "BINARY(16) organisation_id is served as a UUID string");

        repository.insert("T2", "T2", Map.of(), 0, "ACTIVE", "BUSINESS", null, organisation);
        org.mockito.ArgumentCaptor<Object> owner =
                org.mockito.ArgumentCaptor.forClass(Object.class);
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_option_sets"),
                anyString(), eq("T2"), eq("T2"), eq("ACTIVE"), eq(0), eq("BUSINESS"), isNull(),
                owner.capture());
        org.junit.jupiter.api.Assertions.assertArrayEquals(
                com.truereport.shared.uuid.UuidBinaryConverter.toBytes(organisation),
                (byte[]) owner.getValue(),
                "the owning organisation is written as its 16-byte UUID");
    }

    @Test
    void insertUpdateAndStatusWrites() throws Exception {
        stubQueries(List.of(setCols("set-1", "TEMP", "Temp", "CHECKLIST")), List.of());

        var inserted = repository.insert("TEMP", "Temp", Map.of("name", Map.of("es", "Temporal")), 5, "DRAFT", "BUSINESS", null, null);
        assertEquals("TEMP", inserted.code());
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_option_sets"),
                anyString(), eq("TEMP"), eq("Temp"), eq("DRAFT"), eq(5), eq("BUSINESS"), isNull(),
                isNull());
        Mockito.verify(translations).saveOverlays(eq("OPTION_SET"), anyString(), any(), eq("APPROVED"));

        repository.update("set-1", "Renamed", Map.of(), 7, "ACTIVE", "FIELD:f1");
        Mockito.verify(jdbc).update(Mockito.contains("UPDATE platform_option_sets"),
                eq("Renamed"), eq("ACTIVE"), eq(7), eq("FIELD:f1"), eq("set-1"));
        Mockito.verify(translations, Mockito.times(1)).saveOverlays(eq("OPTION_SET"), eq("set-1"), any(), eq("APPROVED"));

        repository.retire("set-1");
        Mockito.verify(jdbc).update(Mockito.contains("status = 'RETIRED'"), eq("set-1"));
    }

    @Test
    void valueWritesAndMapping() throws Exception {
        stubQueries(List.of(setCols("set-1", "SEVERITY", "Severity", "ENUM")),
                List.of(valueCols("v1", "MINOR", "Minor", "option.severity.minor")));

        var values = repository.values("set-1");
        assertEquals("option.severity.minor", values.get(0).labelKey(), "explicit key kept");
        assertEquals("ar:Minor", values.get(0).labelAr());

        var found = repository.findValue("v1");
        assertTrue(found.isPresent());
        var foundByCode = repository.findValueByCode("set-1", "MINOR");
        assertTrue(foundByCode.isPresent());
        assertTrue(repository.findValue("ghost").isEmpty());

        var created = repository.insertValue("set-1", "MINOR", "Minor", "option.severity.minor",
                Map.of(), 1, null, "ACTIVE");
        assertEquals("MINOR", created.code());
        Mockito.verify(jdbc).update(Mockito.contains("INSERT INTO platform_option_values"),
                anyString(), eq("set-1"), eq("MINOR"), eq("Minor"), eq("option.severity.minor"),
                eq("ACTIVE"), eq(1), eq(null));
        Mockito.verify(translations).saveOverlays(eq("OPTION_VALUE"), anyString(), any(), eq("APPROVED"));

        repository.updateValue("v1", "Menor", "option.severity.minor", Map.of(), 2, "{}", "ACTIVE");
        Mockito.verify(jdbc).update(Mockito.contains("UPDATE platform_option_values"),
                eq("Menor"), eq("option.severity.minor"), eq("ACTIVE"), eq(2), eq("{}"), eq("v1"));

        repository.retireValue("v1");
        Mockito.verify(jdbc).update(Mockito.contains("UPDATE platform_option_values SET status = 'RETIRED'"),
                eq("v1"));
    }

    @Test
    void reorderValuesWritesSequentialOrders() {
        repository.reorderValues("set-1", List.of("v2", "MINOR"));
        Mockito.verify(jdbc).update(Mockito.contains("UPDATE platform_option_values SET sort_order = ?"),
                eq(1), eq("set-1"), eq("v2"), eq("v2"));
        Mockito.verify(jdbc).update(Mockito.contains("UPDATE platform_option_values SET sort_order = ?"),
                eq(2), eq("set-1"), eq("MINOR"), eq("MINOR"));
    }

    @Test
    void inUseCountsAndNullFallbacks() {
        Mockito.when(jdbc.queryForObject(Mockito.contains("platform_issue_field_options"),
                eq(Integer.class), eq("v1"))).thenReturn(1);
        assertTrue(repository.valueInUse("v1"));

        Mockito.when(jdbc.queryForObject(Mockito.contains("platform_issue_field_options"),
                eq(Integer.class), eq("v-free"))).thenReturn(0);
        assertFalse(repository.valueInUse("v-free"));

        Mockito.when(jdbc.queryForObject(Mockito.contains("platform_issue_field_options"),
                eq(Integer.class), eq("v-null"))).thenReturn(null);
        assertFalse(repository.valueInUse("v-null"), "null count reads as not in use");

        Mockito.when(jdbc.queryForObject(Mockito.contains("option_set_id = ?"), eq(Integer.class),
                eq("set-1"), eq("set-1"))).thenReturn(3);
        assertTrue(repository.optionSetInUse("set-1"));

        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_option_values"),
                eq(Integer.class), eq("set-1"))).thenReturn(4);
        assertEquals(4, repository.countValues("set-1"));

        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_option_values"),
                eq(Integer.class), eq("set-null"))).thenReturn(null);
        assertEquals(0, repository.countValues("set-null"), "null count reads as zero");
    }

    @Test
    void replaceInUseDeletesExistingAndUpdatesMissing() throws Exception {
        stubQueries(List.of(), List.of());
        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_issue_field_options"),
                eq(Integer.class), eq("field-1"), eq("v-new"))).thenReturn(1);
        Mockito.when(jdbc.queryForObject(Mockito.contains("SELECT COUNT(*) FROM platform_issue_field_options"),
                eq(Integer.class), eq("field-2"), eq("v-new"))).thenReturn(0);

        repository.replaceInUse("v-old", "v-new");

        Mockito.verify(jdbc).update(Mockito.contains("DELETE FROM platform_issue_field_options"),
                eq("field-1"), eq("v-old"));
        Mockito.verify(jdbc).update(Mockito.contains("UPDATE platform_issue_field_options SET option_value_id = ?"),
                eq("v-new"), eq("field-2"), eq("v-old"));
    }

    // ------------------------------------------------- field-scoped sets (O3-02)

    @Test
    void findByDomainKeyFiltersAndKeepsDomainKeyInDto() throws Exception {
        stubQueries(List.of(setCols("set-f", "FIELD_SET", "Field Set", "BUSINESS")), List.of());

        var sets = repository.findByDomainKey("FIELD:f1");

        assertEquals(1, sets.size());
        assertEquals("severity", sets.get(0).domainKey(),
                "domain_key is served on the DTO the picker reads");
        Mockito.verify(jdbc).query(Mockito.contains("WHERE domain_key = ?"),
                any(RowMapper.class), eq("FIELD:f1"));
    }

    @Test
    void fieldScopeBySetCodeMapsOnlyFieldDomains() {
        Mockito.when(jdbc.query(Mockito.contains("domain_key LIKE 'FIELD:%'"), any(RowMapper.class)))
                .thenAnswer(invocation -> {
                    RowMapper<Object> mapper = invocation.getArgument(1);
                    return List.of(
                            mapper.mapRow(rs(Map.of("code", "FS_A", "domain_key", "FIELD:f1"),
                                    Map.of()), 0),
                            mapper.mapRow(rs(Map.of("code", "FS_B", "domain_key", "field:f2"),
                                    Map.of()), 0));
                });

        var scopes = repository.fieldScopeBySetCode();

        assertEquals(Map.of("FS_A", "f1", "FS_B", "f2"), scopes);
    }

    @Test
    void tenantOwnerBySetCodeMapsOnlyTenantOwnedSets() {
        java.util.UUID owner = java.util.UUID.fromString("0198f0a0-0000-7000-8000-00000000000a");
        Mockito.when(jdbc.query(Mockito.contains("organisation_id IS NOT NULL"), any(RowMapper.class)))
                .thenAnswer(invocation -> {
                    RowMapper<Object> mapper = invocation.getArgument(1);
                    return List.of(
                            mapper.mapRow(rs(Map.of("code", "TENANT_SET",
                                    "organisation_id",
                                    com.truereport.shared.uuid.UuidBinaryConverter.toBytes(owner)),
                                    Map.of()), 0),
                            mapper.mapRow(rs(Map.of("code", "ORPHAN_ROW"), Map.of()), 0));
                });

        var owners = repository.tenantOwnerBySetCode();

        assertEquals(Map.of("TENANT_SET", owner.toString()), owners,
                "only rows carrying an organisation are mapped; a null owner is skipped");
    }

    @Test
    void issueFieldExistsCountsRowsWithNullFallback() {
        Mockito.when(jdbc.queryForObject(Mockito.contains("FROM platform_issue_fields WHERE id = ?"),
                        eq(Integer.class), eq("f1")))
                .thenReturn(1, 0, null);

        assertTrue(repository.issueFieldExists("f1"));
        assertFalse(repository.issueFieldExists("f1"));
        assertFalse(repository.issueFieldExists("f1"), "null count reads as missing");
    }
}
