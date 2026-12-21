package com.truereport.masterdata.config;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (checklist items+versions / masterdata config):
 * PlatformItemService branches — metadata draft-only edits, evidence-rule
 * validation, issue-field and measurement-band validators, the
 * safety-critical publish gate, draft creation, reordering — plus
 * PlatformOptionSetService value lifecycle on backend-defined sets.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class MasterdataConfigCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    // Fresh CI databases seed only 'en' as LIVE; a long-lived DB has more
    // languages LIVE with accumulated REVIEWED rows, which arms the
    // safety-critical overlay gate and made the publish below intermittently
    // 409 (nightly run 49234530632, run 12). Deactivate every non-default
    // language for this class and restore every row afterwards so the class
    // measures the same thing on every DB.
    private final java.util.Map<String, String> priorLanguageState = new java.util.LinkedHashMap<>();

    @org.junit.jupiter.api.BeforeEach
    void pinLanguagesInactive() {
        for (var row : jdbc.queryForList(
                "SELECT code, status, active FROM platform_languages WHERE active = TRUE")) {
            String code = String.valueOf(row.get("code"));
            if ("en".equals(code)) {
                continue;
            }
            priorLanguageState.put(code, row.get("status") + ":" + row.get("active"));
            jdbc.update("UPDATE platform_languages SET active = FALSE WHERE code = ?", code);
        }
    }

    private void restoreLanguages() {
        priorLanguageState.forEach((code, state) -> {
            String[] parts = state.split(":");
            try {
                jdbc.update("UPDATE platform_languages SET status = ?, active = ? WHERE code = ?",
                        parts[0], Boolean.parseBoolean(parts[1]), code);
            } catch (RuntimeException ignored) {
            }
        });
        priorLanguageState.clear();
    }

    private final List<String> itemIds = new ArrayList<>();
    private final List<String> versionIds = new ArrayList<>();
    private final List<String> categoryIds = new ArrayList<>();
    private final List<String> optionValueIds = new ArrayList<>();
    private final List<String> optionSetIds = new ArrayList<>();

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

    private static List<String> textList(JsonNode array) {
        List<String> values = new ArrayList<>();
        if (array != null) {
            array.forEach(node -> values.add(node.asText()));
        }
        return values;
    }

    private ResponseEntity<String> raw(String method, String path, String token, Object body) {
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
        return spec.retrieve().toEntity(String.class);
    }

    private JsonNode json(String method, String path, String token, Object body) {
        return read(raw(method, path, token, body).getBody());
    }

    private String tokenOf(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()))
                .get("accessToken").asText();
    }

    private void expectFail(String code, int status, Runnable action) {
        try {
            action.run();
            fail("expected " + status + " " + code);
        } catch (HttpClientErrorException e) {
            assertEquals(status, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains(code), e.getResponseBodyAsString());
        }
    }

    private String createCategory(String plat) {
        // Unique per creation, not per class: a leftover row from an earlier
        // test whose cleanup failed must never collide (CATEGORY_EXISTS 409,
        // nightly run 49223465978 run 18).
        JsonNode created = json("POST", "/api/v1/platform/master/categories", plat, Map.of(
                "code", "FX4M" + java.util.UUID.randomUUID().toString().replace("-", "").substring(0, 10).toUpperCase(),
                "name", "Masterdata Fixture " + RUN,
                "nameAr", "تركيبة FX4",
                "translations", Map.of("name", Map.of(
                        "ar", "تركيبة FX4", "es", "Accesorio FX4", "fr", "Accessoire FX4"))));
        String id = created.get("id").asText();
        categoryIds.add(id);
        return id;
    }

    private JsonNode createItem(String plat, String categoryId, String tag) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("stableCode",
                "FX4-ITM-" + tag + "-" + java.util.UUID.randomUUID().toString().substring(0, 8));
        body.put("categoryId", categoryId);
        body.put("label", "Fixture item " + tag);
        body.put("instruction", "Inspect fixture " + tag);
        body.put("standardSpec", "Spec " + tag);
        body.put("sampleData", false);
        body.put("resultOptions", List.of("NO_ISSUE_OBSERVED", "ATTENTION_RECOMMENDED", "DEFECT_FOUND"));
        JsonNode created = json("POST", "/api/v1/platform/master/items", plat, body);
        String itemId = created.get("item").get("id").asText();
        String versionId = created.get("versions").get(0).get("id").asText();
        itemIds.add(itemId);
        versionIds.add(versionId);
        return created;
    }

    private String itemPath(String itemId, String versionId, String tail) {
        return "/api/v1/platform/master/items/" + itemId + "/versions/" + versionId + "/" + tail;
    }

    @Test
    void metadataReadUpdateAndImmutablePublishedGuard() {
        String plat = tokenOf("platform@truereport.test");
        String cat = createCategory(plat);
        JsonNode item = createItem(plat, cat, "META");
        String itemId = itemIdOf(item);

        JsonNode meta = json("GET", "/api/v1/platform/master/items/" + itemId + "/metadata", plat, null);
        assertEquals(itemId, meta.path("itemId").asText());

        JsonNode updated = json("PUT", "/api/v1/platform/master/items/" + itemId + "/metadata", plat,
                Map.of("measurementUnit", "mm", "sensorTool", "caliper",
                        "standardSpecEn", "Min 3mm fixture", "sortOrder", 42));
        assertEquals("mm", updated.path("measurementUnit").asText());
        assertEquals(42, updated.path("sortOrder").asInt());
        assertEquals("Min 3mm fixture", updated.path("standardSpec").asText());

        expectFail("NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/platform/master/items/" + UUID.randomUUID() + "/metadata", plat, null));

        String publishedItem = jdbc.queryForObject(
                "SELECT CAST(i.id AS CHAR) FROM platform_items i "
                        + "JOIN platform_item_versions v ON v.item_id = i.id "
                        + "WHERE v.status = 'PUBLISHED' AND NOT EXISTS "
                        + "(SELECT 1 FROM platform_item_versions d WHERE d.item_id = i.id "
                        + "AND d.status = 'DRAFT') LIMIT 1", String.class);
        expectFail("VERSION_IMMUTABLE", 409, () -> raw("PUT",
                "/api/v1/platform/master/items/" + publishedItem + "/metadata", plat,
                Map.of("measurementUnit", "cm")));

        String wsA = tokenOf("admin.a@truereport.test");
        expectFail("FORBIDDEN", 403, () -> raw("GET",
                "/api/v1/platform/master/items/" + itemId + "/metadata", wsA, null));
    }

    private String itemIdOf(JsonNode created) {
        return created.get("item").get("id").asText();
    }

    private String versionIdOf(JsonNode created) {
        return created.get("versions").get(0).get("id").asText();
    }

    @Test
    void configReadAndEvidenceRuleValidation() {
        String plat = tokenOf("platform@truereport.test");
        JsonNode item = createItem(plat, createCategory(plat), "CFG");
        String itemId = itemIdOf(item);
        String versionId = versionIdOf(item);

        JsonNode config = json("GET", itemPath(itemId, versionId, "config"), plat, null);
        assertTrue(config.path("metadata").isObject(), config.toString());
        assertTrue(config.path("evidenceRules").isArray(), config.toString());

        String rulesPath = itemPath(itemId, versionId, "evidence-rules");
        expectFail("EVIDENCE_RULES_INVALID", 422, () -> raw("PUT", rulesPath, plat,
                Map.of("rules", List.of(Map.of(
                        "resultCode", "EXPLODED", "minPhotos", 1, "minVideos", 0,
                        "minNotesChars", 0, "requiredEvidenceType", "PHOTO")))));
        expectFail("EVIDENCE_RULES_INVALID", 422, () -> raw("PUT", rulesPath, plat,
                Map.of("rules", List.of(Map.of(
                        "resultCode", "DEFECT_FOUND", "minPhotos", 1, "minVideos", 0,
                        "minNotesChars", 0, "requiredEvidenceType", "HOLOGRAM")))));
        expectFail("EVIDENCE_RULES_INVALID", 422, () -> raw("PUT", rulesPath, plat,
                Map.of("rules", List.of(Map.of(
                        "resultCode", "DEFECT_FOUND", "minPhotos", 1, "minVideos", 0,
                        "minNotesChars", 0, "requiredEvidenceType", "VIDEO",
                        "minDurationSeconds", 10, "maxDurationSeconds", 5)))));

        JsonNode saved = json("PUT", rulesPath, plat,
                Map.of("rules", List.of(
                        Map.of("resultCode", "DEFECT_FOUND", "minPhotos", 2, "minVideos", 1,
                                "minNotesChars", 0, "requiredEvidenceType", "PHOTO"),
                        Map.of("resultCode", "NO_ISSUE_OBSERVED", "minPhotos", 1, "minVideos", 0,
                                "minNotesChars", 0, "requiredEvidenceType", "PHOTO"))));
        assertEquals(2, saved.size(), saved.toString());
        JsonNode reread = json("GET", rulesPath, plat, null);
        assertEquals(2, reread.size());
    }

    @Test
    void issueFieldAndBandValidation() {
        String plat = tokenOf("platform@truereport.test");
        JsonNode item = createItem(plat, createCategory(plat), "FLD");
        String itemId = itemIdOf(item);
        String versionId = versionIdOf(item);

        String fieldsPath = itemPath(itemId, versionId, "issue-fields");
        expectFail("ISSUE_FIELDS_INVALID", 422, () -> raw("PUT", fieldsPath, plat,
                Map.of("fields", List.of(
                        Map.of("fieldCode", "SEVERITY", "label", "Severity", "inputType", "TEXT"),
                        Map.of("fieldCode", "SEVERITY", "label", "Again", "inputType", "TEXT")))));
        expectFail("ISSUE_FIELDS_INVALID", 422, () -> raw("PUT", fieldsPath, plat,
                Map.of("fields", List.of(Map.of(
                        "fieldCode", "SEVERITY", "label", "Severity", "inputType", "SELECT")))));
        expectFail("ISSUE_FIELDS_INVALID", 422, () -> raw("PUT", fieldsPath, plat,
                Map.of("fields", List.of(Map.of(
                        "fieldCode", "SEVERITY", "label", "Severity", "inputType", "SELECT",
                        "optionSetCode", "NOPE_SET")))));
        expectFail("ISSUE_FIELDS_INVALID", 422, () -> raw("PUT", fieldsPath, plat,
                Map.of("fields", List.of(Map.of(
                        "fieldCode", "DEPTH", "label", "Depth", "inputType", "NUMBER",
                        "minValue", 10, "maxValue", 5)))));

        JsonNode savedFields = json("PUT", fieldsPath, plat,
                Map.of("fields", List.of(Map.of(
                        "fieldCode", "SEVERITY", "label", "Severity", "inputType", "TEXT",
                        "required", false, "requiredForStatuses", List.of(), "sortOrder", 0))));
        assertEquals(1, savedFields.size(), savedFields.toString());

        String bandsPath = itemPath(itemId, versionId, "measurement-bands");
        expectFail("MEASUREMENT_BANDS_INVALID", 422, () -> raw("PUT", bandsPath, plat,
                Map.of("bands", List.of(Map.of(
                        "fieldCode", "TREAD", "unitCode", "mm", "direction", "SIDEWAYS",
                        "minValue", 0, "maxValue", 3, "resultCode", "DEFECT_FOUND",
                        "defaultScore", 20, "label", "Worn", "sortOrder", 0)))));
        expectFail("MEASUREMENT_BANDS_INVALID", 422, () -> raw("PUT", bandsPath, plat,
                Map.of("bands", List.of(
                        Map.of("fieldCode", "TREAD", "unitCode", "mm", "direction", "LOWER_IS_BETTER",
                                "minValue", 0, "maxValue", 5, "resultCode", "DEFECT_FOUND",
                                "defaultScore", 20, "label", "Worn", "sortOrder", 0),
                        Map.of("fieldCode", "TREAD", "unitCode", "mm", "direction", "LOWER_IS_BETTER",
                                "minValue", 4, "maxValue", 9, "resultCode", "ATTENTION_RECOMMENDED",
                                "defaultScore", 50, "label", "Ok", "sortOrder", 1)))));

        JsonNode savedBands = json("PUT", bandsPath, plat,
                Map.of("bands", List.of(
                        Map.of("fieldCode", "TREAD", "unitCode", "mm", "direction", "LOWER_IS_BETTER",
                                "minValue", 0, "maxValue", 3, "resultCode", "DEFECT_FOUND",
                                "defaultScore", 20, "label", "Worn", "sortOrder", 0),
                        Map.of("fieldCode", "TREAD", "unitCode", "mm", "direction", "LOWER_IS_BETTER",
                                "minValue", 3, "maxValue", 9, "resultCode", "NO_ISSUE_OBSERVED",
                                "defaultScore", 90, "label", "Good", "sortOrder", 1))));
        assertEquals(2, savedBands.size(), savedBands.toString());
    }

    @Test
    void assembledDraftSaveIsSingleTxWithOptimisticVersion() {
        String plat = tokenOf("platform@truereport.test");
        JsonNode item = createItem(plat, createCategory(plat), "ASM");
        String itemId = itemIdOf(item);
        String versionId = versionIdOf(item);
        String path = itemPath(itemId, versionId, "assembled");

        JsonNode saved = json("PUT", path, plat, Map.of(
                "expectedVersion", 0,
                "metadata", Map.of("measurementUnit", "mm", "sensorTool", "caliper",
                        "standardSpecEn", "Assembled spec", "sortOrder", 7),
                "label", "Assembled label",
                "instruction", "Assembled instruction",
                "evidenceRules", List.of(Map.of(
                        "resultCode", "DEFECT_FOUND", "minPhotos", 2, "minVideos", 1,
                        "minNotesChars", 0, "requiredEvidenceType", "PHOTO")),
                "issueFields", List.of(Map.of(
                        "fieldCode", "SEVERITY", "label", "Severity", "inputType", "TEXT",
                        "required", false, "requiredForStatuses", List.of(), "sortOrder", 0)),
                "measurementBands", List.of(Map.of(
                        "fieldCode", "TREAD", "unitCode", "mm", "direction", "LOWER_IS_BETTER",
                        "minValue", 0, "maxValue", 3, "resultCode", "DEFECT_FOUND",
                        "defaultScore", 20, "label", "Worn", "sortOrder", 0))));
        JsonNode config = saved.path("config");
        assertEquals("mm", config.path("metadata").path("measurementUnit").asText(),
                saved.toString());
        assertEquals(1, config.path("evidenceRules").size(), saved.toString());
        assertEquals(1, config.path("issueFields").size(), saved.toString());
        assertEquals(1, config.path("measurementBands").size(), saved.toString());
        int rowVersion = saved.path("rowVersion").asInt();
        assertTrue(rowVersion > 0, saved.toString());

        // Every part of the one assembled write is persisted.
        JsonNode reread = json("GET", itemPath(itemId, versionId, "config"), plat, null);
        assertEquals("mm", reread.path("metadata").path("measurementUnit").asText());
        assertEquals("caliper", reread.path("metadata").path("sensorTool").asText());
        assertEquals(7, reread.path("metadata").path("sortOrder").asInt());
        assertEquals(1, reread.path("evidenceRules").size());
        assertEquals(1, reread.path("issueFields").size());
        assertEquals(1, reread.path("measurementBands").size());
        assertEquals("Assembled label", json("GET",
                "/api/v1/platform/master/items/" + itemId, plat, null)
                .path("versions").get(0).path("label").asText());

        // A stale token is a 409 and writes nothing.
        expectFail("VERSION_CONFLICT", 409, () -> raw("PUT", path, plat,
                Map.of("expectedVersion", 0, "label", "Stale label")));
        assertEquals("Assembled label", json("GET",
                "/api/v1/platform/master/items/" + itemId, plat, null)
                .path("versions").get(0).path("label").asText());

        // Invalid parts are collected into one 422 with part-prefixed fields.
        try {
            raw("PUT", path, plat, Map.of(
                    "expectedVersion", rowVersion,
                    "label", " ",
                    "measurementBands", List.of(Map.of(
                            "fieldCode", "TREAD", "unitCode", "mm",
                            "direction", "LOWER_IS_BETTER", "minValue", 5, "maxValue", 2,
                            "resultCode", "DEFECT_FOUND", "defaultScore", 20,
                            "label", "Bad", "sortOrder", 0))));
            fail("expected 422 ITEM_DRAFT_INVALID");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value(), e.getResponseBodyAsString());
            String body = e.getResponseBodyAsString();
            assertTrue(body.contains("ITEM_DRAFT_INVALID"), body);
            assertTrue(body.contains("source.label"), body);
            assertTrue(body.contains("measurementBands"), body);
        }
        // The rejected save changed nothing (label + bands intact).
        JsonNode afterReject = json("GET", itemPath(itemId, versionId, "config"), plat, null);
        assertEquals(1, afterReject.path("measurementBands").size());
        assertEquals("Assembled label", json("GET",
                "/api/v1/platform/master/items/" + itemId, plat, null)
                .path("versions").get(0).path("label").asText());
    }

    @Test
    void multiPointLabelsRoundTripAndInvalidListsAreRejected() {
        String plat = tokenOf("platform@truereport.test");
        JsonNode item = createItem(plat, createCategory(plat), "MPT");
        String itemId = itemIdOf(item);
        String versionId = versionIdOf(item);
        String metaPath = "/api/v1/platform/master/items/" + itemId + "/metadata";

        JsonNode updated = json("PUT", metaPath, plat, Map.of(
                "multiPoint", true,
                "multiPointLabels", List.of(" LEFT ", "Right", "Inner")));
        assertEquals(List.of("LEFT", "Right", "Inner"),
                textList(updated.path("multiPointLabels")), updated.toString());
        JsonNode reread = json("GET", metaPath, plat, null);
        assertEquals(List.of("LEFT", "Right", "Inner"),
                textList(reread.path("multiPointLabels")), reread.toString());
        assertTrue(reread.path("multiPoint").asBoolean(), reread.toString());

        // One is too few, thirteen too many, blanks and case-duplicates invalid.
        for (List<String> invalid : List.of(
                List.of("ONLY_ONE"),
                List.of("1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13"),
                List.of("LEFT", " "),
                List.of("LEFT", "left"))) {
            expectFail("MULTI_POINT_LABELS_INVALID", 422,
                    () -> raw("PUT", metaPath, plat, Map.of("multiPointLabels", invalid)));
        }
        assertEquals(List.of("LEFT", "Right", "Inner"),
                textList(json("GET", metaPath, plat, null).path("multiPointLabels")),
                "a rejected save changes nothing");

        // The assembled editor save persists the same list and reports it back.
        String assembledPath = itemPath(itemId, versionId, "assembled");
        JsonNode saved = json("PUT", assembledPath, plat, Map.of(
                "metadata", Map.of("multiPointLabels", List.of("Front", "Rear"))));
        assertEquals(List.of("Front", "Rear"),
                textList(saved.path("config").path("metadata").path("multiPointLabels")),
                saved.toString());
        assertEquals(List.of("Front", "Rear"),
                textList(json("GET", itemPath(itemId, versionId, "config"), plat, null)
                        .path("metadata").path("multiPointLabels")));

        // Assembled saves collect the invalid part into one 422.
        try {
            raw("PUT", assembledPath, plat,
                    Map.of("metadata", Map.of("multiPointLabels", List.of("Front", "front"))));
            fail("expected 422 ITEM_DRAFT_INVALID");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains("ITEM_DRAFT_INVALID"),
                    e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains("metadata.multiPointLabels"),
                    e.getResponseBodyAsString());
        }
    }

    @Test
    void safetyPublishGateRequiresEvidenceThenTranslationBlockersRemain() {
        String plat = tokenOf("platform@truereport.test");
        JsonNode item = createItem(plat, createCategory(plat), "SAF");
        String itemId = itemIdOf(item);
        String versionId = versionIdOf(item);

        json("PUT", "/api/v1/platform/master/items/" + itemId + "/metadata", plat,
                Map.of("safetyCritical", true));

        // Seed reviewed translations so the translation gate passes and the
        // safety-evidence gate is the one that blocks publishing.
        for (String lang : List.of("es", "fr", "ar")) {
            for (String field : List.of("label", "instruction", "standardSpec")) {
                jdbc.update("""
                        INSERT INTO content_translation
                            (id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at)
                        VALUES (?, 'ITEM', ?, ?, ?, 'Localized FX4', 'AUTHORED', 'REVIEWED', 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                        ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Localized FX4', updated_at = CURRENT_TIMESTAMP
                        """, UUID.randomUUID().toString(), versionId, field, lang);
            }
        }

        String publishPath = "/api/v1/platform/master/items/" + itemId
                + "/versions/" + versionId + "/publish";
        expectFail("SAFETY_EVIDENCE_REQUIRED", 422,
                () -> raw("POST", publishPath, plat, null));

        json("PUT", itemPath(itemId, versionId, "evidence-rules"), plat,
                Map.of("rules", List.of(Map.of(
                        "resultCode", "DEFECT_FOUND", "minPhotos", 2, "minVideos", 1,
                        "minNotesChars", 0, "requiredEvidenceType", "PHOTO"))));

        ResponseEntity<String> published = raw("POST", publishPath, plat, null);
        assertEquals(200, published.getStatusCode().value(), published.getBody());
    }

    @Test
    void draftCreationAndItemReorder() {
        String plat = tokenOf("platform@truereport.test");
        String cat = createCategory(plat);
        JsonNode first = createItem(plat, cat, "ONE");
        JsonNode second = createItem(plat, cat, "TWO");
        String firstId = itemIdOf(first);
        String secondId = itemIdOf(second);

        expectFail("DRAFT_EXISTS", 409, () -> raw("POST",
                "/api/v1/platform/master/items/" + firstId + "/draft", plat, null));
        for (String lang : List.of("es", "fr", "ar")) {
            for (String field : List.of("label", "instruction", "standardSpec")) {
                jdbc.update("""
                        INSERT INTO content_translation
                            (id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at)
                        VALUES (?, 'ITEM', ?, ?, ?, 'Localized FX4', 'AUTHORED', 'REVIEWED', 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                        ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Localized FX4', updated_at = CURRENT_TIMESTAMP
                        """, UUID.randomUUID().toString(), versionIdOf(first), field, lang);
            }
        }
        // Assert the publish instead of ignoring it: a blocked publish used to
        // surface later as a bare 500 from /draft (run 18).
        json("POST", "/api/v1/platform/master/items/" + firstId
                + "/versions/" + versionIdOf(first) + "/publish", plat, null);
        JsonNode draft = json("POST", "/api/v1/platform/master/items/" + firstId + "/draft", plat, null);
        String newVersionId = draft.path("versions").get(0).path("id").asText();
        assertNotEquals(versionIdOf(first), newVersionId);
        versionIds.add(newVersionId);

        raw("PUT", "/api/v1/platform/master/items/reorder", plat,
                Map.of("orderedIds", List.of(secondId, firstId)));
        int secondOrder = json("GET", "/api/v1/platform/master/items/" + secondId + "/metadata",
                plat, null).path("sortOrder").asInt();
        int firstOrder = json("GET", "/api/v1/platform/master/items/" + firstId + "/metadata",
                plat, null).path("sortOrder").asInt();
        assertTrue(secondOrder < firstOrder,
                "reorder reflected: second=" + secondOrder + " first=" + firstOrder);
    }

    @Test
    void optionSetValueLifecycleOnBackendDefinedSet() {
        String plat = tokenOf("platform@truereport.test");
        JsonNode sets = json("GET", "/api/v1/platform/master/option-sets", plat, null);
        assertTrue(sets.isArray() && sets.size() > 0, sets.toString());
        String setId = sets.get(0).path("id").asText();
        assertTrue(sets.get(0).path("capabilities").path("canAddValue").asBoolean(),
                "platform owner gets write capabilities: " + sets.get(0));
        JsonNode statusSet = null;
        for (JsonNode set : sets) {
            if ("STATUS".equals(set.path("setKind").asText())) {
                statusSet = set;
                break;
            }
        }
        assertNotNull(statusSet, "seeded STATUS taxonomy is listed");
        assertFalse(statusSet.path("capabilities").path("canEdit").asBoolean(), statusSet.toString());
        assertEquals("BACKEND_DEFINED",
                statusSet.path("capabilities").path("lockedReason").asText(), statusSet.toString());
        assertTrue(statusSet.has("domainKey") && !statusSet.path("domainKey").asText().isEmpty(),
                "domainKey is served on the DTO: " + statusSet);

        // O3-02: field-specific sets scope by domain_key = FIELD:{issueFieldId};
        // an unknown field is refused and the per-field listing filter is served.
        expectFail("OPTION_SET_FIELD_UNKNOWN", 422, () -> raw("POST",
                "/api/v1/platform/master/option-sets", plat,
                Map.of("code", "FX4FIELD" + RUN, "name", "Fixture field set",
                        "setKind", "BUSINESS", "domainKey", "FIELD:" + UUID.randomUUID())));
        JsonNode fieldSets = json("GET",
                "/api/v1/platform/master/option-sets?issueFieldId=" + UUID.randomUUID(),
                plat, null);
        assertTrue(fieldSets.isArray() && fieldSets.isEmpty(), fieldSets.toString());

        // STATUS/ENUM sets are backend-defined; business sets are admin-managed.
        expectFail("OPTION_SET_BACKEND_DEFINED", 422, () -> raw("POST",
                "/api/v1/platform/master/option-sets", plat,
                Map.of("code", "FX4SET" + RUN, "name", "Fixture set", "setKind", "STATUS")));

        JsonNode createdSet = json("POST", "/api/v1/platform/master/option-sets", plat,
                Map.of("code", "FX4BIZ" + RUN, "name", "Fixture business set",
                        "setKind", "BUSINESS", "sortOrder", 900));
        optionSetIds.add(createdSet.path("id").asText());
        assertEquals("BUSINESS", createdSet.path("setKind").asText(), createdSet.toString());
        assertTrue(createdSet.path("capabilities").path("canEdit").asBoolean(),
                createdSet.toString());

        String code = "FX4V" + RUN;
        JsonNode value = json("POST", "/api/v1/platform/master/option-sets/" + setId + "/values",
                plat, Map.of("code", code, "label", "Fixture value", "sortOrder", 900));
        String valueId = value.path("id").asText();
        optionValueIds.add(valueId);
        assertEquals(code.toUpperCase(), value.path("code").asText());

        expectFail("OPTION_VALUE_EXISTS", 409, () -> raw("POST",
                "/api/v1/platform/master/option-sets/" + setId + "/values",
                plat, Map.of("code", code, "label", "Dup", "sortOrder", 901)));

        JsonNode updated = json("PUT",
                "/api/v1/platform/master/option-sets/" + setId + "/values/" + valueId, plat,
                Map.of("code", code, "label", "Fixture value updated", "sortOrder", 900));
        assertEquals("Fixture value updated", updated.path("label").asText());

        JsonNode values = json("GET", "/api/v1/platform/master/option-sets/" + setId + "/values",
                plat, null);
        assertTrue(values.toString().contains(code.toUpperCase()), values.toString());

        JsonNode retired = json("POST",
                "/api/v1/platform/master/option-sets/" + setId + "/values/" + valueId + "/retire",
                plat, Map.of());
        assertTrue(retired.path("status").asText().contains("RETIRED")
                || retired.path("status").asText().equals("INACTIVE"), retired.toString());

        expectFail("NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/platform/master/option-sets/" + UUID.randomUUID(), plat, null));
    }

    @AfterEach
    void cleanup() {
        restoreLanguages();
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String vid : versionIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", vid);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", vid);
                }
                for (String vid : versionIds) {
                    for (String table : List.of("platform_issue_field_options",
                            "platform_issue_fields", "platform_item_evidence_rules",
                            "platform_measurement_bands")) {
                        try {
                            jdbc.update("DELETE FROM " + table + " WHERE item_version_id = ?", vid);
                        } catch (RuntimeException ignored) {
                        }
                    }
                    jdbc.update("DELETE FROM platform_item_versions WHERE id = ?", vid);
                }
                for (String iid : itemIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", iid);
                    jdbc.update("DELETE FROM platform_items WHERE id = ?", iid);
                }
                for (String vid : optionValueIds) {
                    try {
                        jdbc.update("DELETE FROM platform_option_values WHERE id = ?", vid);
                    } catch (RuntimeException ignored) {
                    }
                }
                for (String sid : optionSetIds) {
                    jdbc.update("DELETE FROM platform_option_values WHERE option_set_id = ?", sid);
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", sid);
                    jdbc.update("DELETE FROM platform_option_sets WHERE id = ?", sid);
                }
                for (String cid : categoryIds) {
                    // Category create-time translations live in
                    // content_translation keyed by the category id; deleting
                    // only the category leaked CATEGORY/ar PENDING_REVIEW rows
                    // into the shared review queue on every run (S12 flake
                    // root-caused via nightly run 49201611479).
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", cid);
                    jdbc.update("DELETE FROM platform_categories WHERE id = ?", cid);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
