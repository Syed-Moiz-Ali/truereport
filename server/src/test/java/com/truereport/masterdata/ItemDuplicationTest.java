package com.truereport.masterdata;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * C3-01: duplication mints a new item + version identity and re-inserts every
 * child row (translations, issue fields, bands, evidence rules, list payload)
 * under the copy. Editing the copy must never change the original.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ItemDuplicationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private org.springframework.jdbc.core.JdbcTemplate jdbc;

    @LocalServerPort
    private int port;

    private final List<String> itemIds = new ArrayList<>();
    private final List<String> versionIds = new ArrayList<>();

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private JsonNode read(String body) {
        try {
            return objectMapper.readTree(body);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String raw(String method, String path, String token, Object body) {
        var req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "PUT" -> client().put().uri(path).contentType(MediaType.APPLICATION_JSON);
            default -> throw new IllegalArgumentException(method);
        };
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        var spec = body == null ? req : ((RestClient.RequestBodySpec) req).body(body);
        return spec.retrieve().toEntity(String.class).getBody();
    }

    private JsonNode json(String method, String path, String token, Object body) {
        return read(raw(method, path, token, body));
    }

    private String tokenOf(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()))
                .get("accessToken").asText();
    }

    private int count(String sql, Object... args) {
        Integer value = jdbc.queryForObject(sql, Integer.class, args);
        return value == null ? 0 : value;
    }

    private String activeCategory() {
        List<String> ids = jdbc.queryForList(
                "SELECT id FROM platform_categories WHERE status = 'ACTIVE' "
                        + "ORDER BY sort_order, code LIMIT 1", String.class);
        if (ids.isEmpty()) {
            throw new IllegalStateException("No ACTIVE category in the test database");
        }
        return ids.get(0);
    }

    @AfterEach
    void cleanup() {
        jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
        try {
            for (String vid : versionIds) {
                List<String> fieldIds = jdbc.queryForList(
                        "SELECT id FROM platform_issue_fields WHERE item_version_id = ?",
                        String.class, vid);
                List<String> bandIds = jdbc.queryForList(
                        "SELECT id FROM platform_measurement_bands WHERE item_version_id = ?",
                        String.class, vid);
                List<String> entities = new ArrayList<>();
                entities.add(vid);
                entities.addAll(fieldIds);
                entities.addAll(bandIds);
                for (String entity : entities) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", entity);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", entity);
                }
                jdbc.update("DELETE FROM platform_issue_field_options WHERE issue_field_id IN "
                        + "(SELECT id FROM platform_issue_fields WHERE item_version_id = ?)", vid);
                jdbc.update("DELETE FROM platform_issue_fields WHERE item_version_id = ?", vid);
                jdbc.update("DELETE FROM platform_evidence_rules WHERE item_version_id = ?", vid);
                jdbc.update("DELETE FROM platform_measurement_bands WHERE item_version_id = ?", vid);
                jdbc.update("DELETE FROM platform_item_version_result_options WHERE item_version_id = ?", vid);
                jdbc.update("DELETE FROM platform_item_version_reason_codes WHERE item_version_id = ?", vid);
                jdbc.update("DELETE FROM platform_item_version_equipment WHERE item_version_id = ?", vid);
                jdbc.update("DELETE FROM platform_item_versions WHERE id = ?", vid);
            }
            for (String iid : itemIds) {
                jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", iid);
                jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", iid);
                jdbc.update("DELETE FROM localized_content WHERE entity_id = UNHEX(REPLACE(?, '-', ''))", iid);
                jdbc.update("DELETE FROM platform_items WHERE id = ?", iid);
            }
        } finally {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            itemIds.clear();
            versionIds.clear();
        }
    }

    @Test
    void duplicateCopiesEveryChildRowIndependently() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = activeCategory();

        Map<String, Object> create = new LinkedHashMap<>();
        create.put("stableCode", "C3D_ITEM_" + RUN);
        create.put("categoryId", categoryId);
        create.put("label", "C3 source item " + RUN);
        create.put("instruction", "Inspect the source.");
        create.put("standardSpec", "Source standard");
        create.put("sampleData", false);
        create.put("resultOptions", List.of("DEFECT_FOUND"));
        create.put("severityPolicy", "{\"critical\":true}");
        create.put("applicability", "{\"fuel\":\"any\"}");
        create.put("reasonCodes", List.of());
        create.put("equipmentIds", List.of());
        create.put("noteRequirement", "OPTIONAL");
        create.put("evidenceRequirement", "REQUIRED");
        create.put("minPhotos", 1);
        create.put("measurementUnit", "BAR");
        create.put("sensorTool", "Pressure gauge");
        create.put("safetyCritical", false);
        create.put("multiPoint", true);
        create.put("maxTyreAgeYears", 4);
        create.put("allowFreeTextNote", true);
        create.put("sortOrder", 7);
        create.put("translations", Map.of("label", Map.of("ar", "عنصر C3 المصدر")));

        JsonNode created = json("POST", "/api/v1/platform/master/items", plat, create);
        String itemId = created.path("item").path("id").asText();
        String versionId = created.path("versions").get(0).path("id").asText();
        itemIds.add(itemId);
        versionIds.add(versionId);

        json("PUT", "/api/v1/platform/master/items/" + itemId + "/versions/" + versionId
                + "/issue-fields", plat, Map.of("fields", List.of(Map.of(
                "fieldCode", "DAMAGE_LOCATION", "label", "Damage location",
                "inputType", "TEXT", "required", true, "sortOrder", 0,
                "translations", Map.of("label", Map.of("ar", "موقع الضرر"))))));
        json("PUT", "/api/v1/platform/master/items/" + itemId + "/versions/" + versionId
                + "/measurement-bands", plat, Map.of("bands", List.of(Map.of(
                "fieldCode", "DAMAGE_LOCATION", "unitCode", "BAR",
                "direction", "HIGHER_IS_BETTER", "minValue", 0, "maxValue", 10,
                "resultCode", "DEFECT_FOUND", "defaultScore", 0, "label", "Low band",
                "sortOrder", 0,
                "translations", Map.of("label", Map.of("ar", "نطاق منخفض"))))));
        json("PUT", "/api/v1/platform/master/items/" + itemId + "/versions/" + versionId
                + "/evidence-rules", plat, Map.of("rules", List.of(Map.of(
                "resultCode", "DEFECT_FOUND", "minPhotos", 2, "minVideos", 1,
                "minNotesChars", 3, "requiredEvidenceType", "PHOTO"))));

        JsonNode duplicated = json("POST",
                "/api/v1/platform/master/items/" + itemId + "/duplicate", plat, null);
        String copyItemId = duplicated.path("item").path("id").asText();
        String copyVersionId = duplicated.path("versions").get(0).path("id").asText();
        itemIds.add(copyItemId);
        versionIds.add(copyVersionId);

        assertNotEquals(itemId, copyItemId);
        assertNotEquals(versionId, copyVersionId);
        assertEquals("DRAFT", duplicated.path("item").path("status").asText());
        assertEquals("DRAFT", duplicated.path("versions").get(0).path("status").asText());
        assertEquals("C3 source item " + RUN + " (copy)",
                duplicated.path("versions").get(0).path("label").asText());
        assertTrue(duplicated.path("item").path("stableCode").asText()
                .startsWith("C3D_ITEM_" + RUN + "_COPY"));

        // Item + version payload copied.
        Map<String, Object> sourceVersion = jdbc.queryForMap(
                "SELECT * FROM platform_item_versions WHERE id = ?", versionId);
        Map<String, Object> copyVersion = jdbc.queryForMap(
                "SELECT * FROM platform_item_versions WHERE id = ?", copyVersionId);
        assertEquals(sourceVersion.get("severity_policy_json"), copyVersion.get("severity_policy_json"));
        assertEquals(sourceVersion.get("applicability_json"), copyVersion.get("applicability_json"));
        assertEquals(sourceVersion.get("max_tyre_age_years"), copyVersion.get("max_tyre_age_years"));
        assertEquals(jdbc.queryForObject(
                        "SELECT sort_order FROM platform_items WHERE id = ?", Integer.class, itemId),
                jdbc.queryForObject(
                        "SELECT sort_order FROM platform_items WHERE id = ?", Integer.class, copyItemId));
        assertEquals(0, count("SELECT COUNT(*) FROM platform_items WHERE id = ? AND "
                + "current_published_version_id IS NOT NULL", copyItemId));

        // Child rows: same shape, disjoint identities.
        List<String> sourceFields = jdbc.queryForList(
                "SELECT id FROM platform_issue_fields WHERE item_version_id = ?", String.class, versionId);
        List<String> copyFields = jdbc.queryForList(
                "SELECT id FROM platform_issue_fields WHERE item_version_id = ?", String.class, copyVersionId);
        assertEquals(sourceFields.size(), copyFields.size());
        assertTrue(copyFields.stream().noneMatch(sourceFields::contains));

        List<String> sourceBands = jdbc.queryForList(
                "SELECT id FROM platform_measurement_bands WHERE item_version_id = ?",
                String.class, versionId);
        List<String> copyBands = jdbc.queryForList(
                "SELECT id FROM platform_measurement_bands WHERE item_version_id = ?",
                String.class, copyVersionId);
        assertEquals(sourceBands.size(), copyBands.size());
        assertTrue(copyBands.stream().noneMatch(sourceBands::contains));

        List<String> sourceRules = jdbc.queryForList(
                "SELECT id FROM platform_evidence_rules WHERE item_version_id = ?",
                String.class, versionId);
        List<String> copyRules = jdbc.queryForList(
                "SELECT id FROM platform_evidence_rules WHERE item_version_id = ?",
                String.class, copyVersionId);
        assertEquals(sourceRules.size(), copyRules.size());
        assertTrue(copyRules.stream().noneMatch(sourceRules::contains));

        assertEquals(1, count("SELECT COUNT(*) FROM platform_item_version_result_options "
                + "WHERE item_version_id = ?", copyVersionId));

        // Translations copied under the new version as PENDING_REVIEW.
        assertEquals(1, count("SELECT COUNT(*) FROM content_translation WHERE entity_type = 'ITEM' "
                + "AND entity_id = ? AND lang = 'ar' AND status = 'PENDING_REVIEW'", copyVersionId));
        assertTrue(count("SELECT COUNT(*) FROM content_translation WHERE entity_type = 'ISSUE_FIELD' "
                + "AND entity_id IN (" + placeholders(copyFields) + ")", copyFields.toArray()) > 0);

        // Independence: edit the copy; the source rows keep their values.
        String copyFieldId = copyFields.get(0);
        Map<String, Object> copyField = jdbc.queryForMap(
                "SELECT * FROM platform_issue_fields WHERE id = ?", copyFieldId);
        Map<String, Object> sourceField = jdbc.queryForMap(
                "SELECT * FROM platform_issue_fields WHERE id = ?", sourceFields.get(0));
        json("PUT", "/api/v1/platform/master/items/" + copyItemId + "/versions/"
                + copyVersionId + "/issue-fields", plat, Map.of("fields", List.of(Map.of(
                "fieldCode", copyField.get("field_code"), "label", "Copy edited label",
                "inputType", "TEXT", "required", false, "sortOrder", 0))));
        assertEquals(sourceField.get("label"), jdbc.queryForObject(
                "SELECT label FROM platform_issue_fields WHERE id = ?",
                String.class, sourceFields.get(0)));
        // The PUT replaces rows, so the copy's old field id is gone: read by
        // code inside the copy version instead.
        assertEquals("Copy edited label", jdbc.queryForObject(
                "SELECT label FROM platform_issue_fields WHERE item_version_id = ? "
                        + "AND field_code = ?",
                String.class, copyVersionId, copyField.get("field_code")));

        Map<String, Object> metadata = new LinkedHashMap<>();
        metadata.put("measurementUnit", "MM");
        json("PUT", "/api/v1/platform/master/items/" + copyItemId + "/metadata", plat, metadata);
        assertEquals("BAR", jdbc.queryForObject(
                "SELECT measurement_unit FROM platform_item_versions WHERE id = ?",
                String.class, versionId));
        assertEquals("MM", jdbc.queryForObject(
                "SELECT measurement_unit FROM platform_item_versions WHERE id = ?",
                String.class, copyVersionId));

        // A second duplicate never collides on the stable code.
        JsonNode second = json("POST",
                "/api/v1/platform/master/items/" + itemId + "/duplicate", plat, null);
        itemIds.add(second.path("item").path("id").asText());
        versionIds.add(second.path("versions").get(0).path("id").asText());
        assertNotEquals(duplicated.path("item").path("stableCode").asText(),
                second.path("item").path("stableCode").asText());
        assertFalse(second.path("item").path("stableCode").asText().isBlank());
    }

    private static String placeholders(List<String> values) {
        return String.join(",", values.stream().map(v -> "?").toList());
    }
}
