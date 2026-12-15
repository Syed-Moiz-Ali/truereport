package com.truereport.masterdata;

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
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FIX.3 / D-FF-04 + D-FF-05:
 * - create-time translations (map and legacy *Ar fields) persist as
 *   PENDING_REVIEW content_translation rows visible in the review queue;
 * - item publish aggregates ITEM + ISSUE_FIELD blockers into ONE 409
 *   TRANSLATION_REVIEW_REQUIRED response (entityType/entityId/field/lang/
 *   state per issue) instead of failing one group per attempt.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TranslationPublishAggregationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private String categoryId;
    private String itemId;
    private String versionId;
    private String fieldId;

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

    private ResponseEntity<String> postRaw(String path, String token, Object body) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        return body == null ? req.retrieve().toEntity(String.class)
                : req.body(body).retrieve().toEntity(String.class);
    }

    private JsonNode post(String path, String token, Object body) {
        return read(postRaw(path, token, body).getBody());
    }

    private JsonNode put(String path, String token, Object body) {
        String out = client().put().uri(path)
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .body(body).retrieve().body(String.class);
        return read(out);
    }

    private JsonNode get(String path, String token) {
        String out = client().get().uri(path)
                .header("Authorization", "Bearer " + token)
                .retrieve().body(String.class);
        return read(out);
    }

    private String login(String email, String password) {
        return post("/api/v1/auth/login", null,
                Map.of("email", email, "password", password)).get("accessToken").asText();
    }

    private String translationStatus(String entityType, String entityId, String field, String lang) {
        return jdbc.query(
                "SELECT status FROM content_translation WHERE entity_type = ? AND entity_id = ? "
                        + "AND field_name = ? AND lang = ?",
                (rs, i) -> rs.getString(1), entityType, entityId, field, lang)
                .stream().findFirst().orElse(null);
    }

    @Test
    void createTimeTranslationsPersistAndPublishAggregatesBlockers() {
        String tok = login("platform@truereport.test", TestCredentials.devSeedPassword());

        // --- D-FF-05: category create-time translations persisted ----------
        JsonNode category = post("/api/v1/platform/master/categories", tok, Map.of(
                "code", "FX3CAT" + RUN,
                "name", "FX3 Category",
                "nameAr", "فئة FX3",
                "translations", Map.of("name", Map.of(
                        "es", "Categoría FX3", "fr", "Catégorie FX3"))));
        categoryId = category.get("id").asText();
        assertNotNull(categoryId);
        assertEquals("PENDING_REVIEW",
                translationStatus("CATEGORY", categoryId, "name", "ar"));
        assertEquals("PENDING_REVIEW",
                translationStatus("CATEGORY", categoryId, "name", "es"));

        // Desk queue shows the persisted rows. The queue is shared, ordered
        // oldest-first and grows with every run on a long-lived DB, so a
        // fresh row is NOT guaranteed on page 0 (nightly run 49201611479
        // flaked exactly there). Page through a bounded window instead.
        boolean deskSeesCategory = false;
        JsonNode queue = null;
        for (int page = 0; page < 200 && !deskSeesCategory; page++) {
            queue = get("/api/v1/platform/i18n/content/review"
                    + "?lang=ar&state=PENDING_REVIEW&entityType=CATEGORY"
                    + "&page=" + page + "&size=100", tok);
            if (queue.size() == 0) {
                break;
            }
            for (JsonNode row : queue) {
                if (categoryId.equals(row.path("entityId").asText())
                        && "name".equals(row.path("field").asText())) {
                    deskSeesCategory = true;
                }
            }
        }
        assertTrue(deskSeesCategory,
                "review queue must show the create-time ar row within the paged window; last page: "
                        + queue);

        // --- D-FF-05: item create-time translations persisted --------------
        Map<String, Object> itemBody = new LinkedHashMap<>();
        itemBody.put("stableCode", "FX3-ITM-" + RUN);
        itemBody.put("categoryId", categoryId);
        itemBody.put("label", "FX3 Label");
        itemBody.put("instruction", "FX3 Instruction");
        itemBody.put("standardSpec", "FX3 spec");
        itemBody.put("labelAr", "ملصق FX3");
        itemBody.put("instructionAr", "تعليمات FX3");
        itemBody.put("standardSpecAr", "مواصفة FX3");
        itemBody.put("translations", Map.of(
                "label", Map.of("es", "Etiqueta FX3")));
        itemBody.put("sampleData", false);
        itemBody.put("resultOptions", List.of("NO_ISSUE_OBSERVED", "DEFECT_FOUND"));
        JsonNode item = post("/api/v1/platform/master/items", tok, itemBody);
        itemId = item.get("item").get("id").asText();
        versionId = item.get("versions").get(0).get("id").asText();
        assertEquals("PENDING_REVIEW",
                translationStatus("ITEM", versionId, "label", "ar"));
        assertEquals("PENDING_REVIEW",
                translationStatus("ITEM", versionId, "label", "es"));
        assertEquals("PENDING_REVIEW",
                translationStatus("ITEM", versionId, "instruction", "ar"));
        assertEquals("PENDING_REVIEW",
                translationStatus("ITEM", versionId, "standardSpec", "ar"));

        // --- D-FF-04: one aggregated 409 across ITEM + ISSUE_FIELD ---------
        JsonNode fields = put("/api/v1/platform/master/items/" + itemId
                + "/versions/" + versionId + "/issue-fields", tok, Map.of(
                "fields", List.of(Map.of(
                        "fieldCode", "SEVERITY",
                        "label", "Severity",
                        "inputType", "TEXT",
                        "required", false,
                        "requiredForStatuses", List.of(),
                        "sortOrder", 0,
                        "allowedValues", List.of()))));
        fieldId = fields.get(0).get("id").asText();
        assertNotNull(fieldId);

        // Deterministic gate state on fresh DBs: es becomes an "extended"
        // language (the gate only requires overlays for LIVE languages that
        // already have reviewed rows somewhere). One REVIEWED row suffices;
        // every other field/language stays missing/pending and must be
        // reported in the same aggregated response.
        jdbc.update("""
                INSERT INTO content_translation
                    (id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at)
                VALUES (?, 'ITEM', ?, 'label', 'es', 'Etiqueta FX3', 'AUTHORED', 'REVIEWED', 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Etiqueta FX3', updated_at = CURRENT_TIMESTAMP
                """, UUID.randomUUID().toString(), versionId);

        try {
            postRaw("/api/v1/platform/master/items/" + itemId
                    + "/versions/" + versionId + "/publish", tok, null);
            fail("publish with missing overlays must be rejected once, aggregated");
        } catch (HttpClientErrorException e) {
            assertEquals(409, e.getStatusCode().value(), e.getResponseBodyAsString());
            JsonNode body = read(e.getResponseBodyAsString());
            assertEquals("TRANSLATION_REVIEW_REQUIRED", body.get("code").asText());
            JsonNode issues = body.path("translationIssues");
            assertTrue(issues.isArray() && issues.size() >= 3,
                    "expected >=3 aggregated issues, got: " + issues);
            boolean sawItem = false;
            boolean sawIssueField = false;
            for (JsonNode issue : issues) {
                assertTrue(issue.hasNonNull("entityType"), issue.toString());
                assertTrue(issue.hasNonNull("entityId"), issue.toString());
                assertTrue(issue.hasNonNull("field"), issue.toString());
                assertTrue(issue.hasNonNull("lang"), issue.toString());
                assertTrue(issue.hasNonNull("state"), issue.toString());
                sawItem |= "ITEM".equals(issue.get("entityType").asText());
                sawIssueField |= "ISSUE_FIELD".equals(issue.get("entityType").asText());
            }
            assertTrue(sawItem, "aggregated response must include ITEM blockers: " + issues);
            assertTrue(sawIssueField,
                    "aggregated response must include ISSUE_FIELD blockers: " + issues);
        }
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                if (fieldId != null) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", fieldId);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", fieldId);
                }
                if (versionId != null) {
                    jdbc.update("DELETE FROM platform_issue_field_options WHERE issue_field_id IN "
                            + "(SELECT id FROM platform_issue_fields WHERE item_version_id = ?)", versionId);
                    jdbc.update("DELETE FROM platform_issue_fields WHERE item_version_id = ?", versionId);
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", versionId);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", versionId);
                    jdbc.update("DELETE FROM platform_template_items WHERE template_version_id = ?", versionId);
                    jdbc.update("DELETE FROM platform_template_categories WHERE template_version_id = ?", versionId);
                    jdbc.update("DELETE FROM platform_item_versions WHERE id = ?", versionId);
                }
                if (itemId != null) {
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", itemId);
                    jdbc.update("DELETE FROM platform_items WHERE id = ?", itemId);
                }
                if (categoryId != null) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_categories WHERE id = ?", categoryId);
                }
                if (versionId != null) {
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", versionId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
