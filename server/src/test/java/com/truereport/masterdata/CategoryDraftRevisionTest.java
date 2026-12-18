package com.truereport.masterdata;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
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
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * C1-01: category edits write a draft revision instead of mutating the ACTIVE
 * row. Activation keeps the overlay gate but returns the structured 409 with
 * the exact locale/state and next action; drafts are discardable and a
 * category with an unused draft can still be retired.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class CategoryDraftRevisionTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> categoryIds = new ArrayList<>();
    private final List<String> versionIds = new ArrayList<>();
    private final Map<String, String> priorLanguageState = new LinkedHashMap<>();
    private final Set<String> absentLanguages = new HashSet<>();
    private final String probeEntityId = UUID.randomUUID().toString();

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

    private ResponseEntity<String> raw(String method, String path, String token, Object body) {
        var req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "PUT" -> client().put().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "DELETE" -> client().delete().uri(path);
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

    private void expectProblem(String code, int status, Runnable action) {
        try {
            action.run();
            fail("expected " + status + " " + code);
        } catch (HttpClientErrorException e) {
            assertEquals(status, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains(code), e.getResponseBodyAsString());
        }
    }

    private String createCategory(String plat, String tag, boolean withTranslations) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("code", "C1D" + tag + RUN);
        body.put("name", "C1 fixture " + tag);
        if (withTranslations) {
            body.put("translations", Map.of("name", Map.of(
                    "ar", "فئة C1 " + tag, "es", "Categoria C1 " + tag,
                    "fr", "Categorie C1 " + tag)));
        }
        JsonNode created = json("POST", "/api/v1/platform/master/categories", plat, body);
        String id = created.get("id").asText();
        categoryIds.add(id);
        return id;
    }

    /** Saves an edit through the compatibility PUT and returns the pending draft. */
    private JsonNode saveDraft(String plat, String categoryId, String name,
                               Map<String, Map<String, String>> translations) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("name", name);
        body.put("status", "DRAFT");
        if (translations != null) {
            body.put("translations", translations);
        }
        JsonNode response = json("PUT", "/api/v1/platform/master/categories/" + categoryId,
                plat, body);
        String versionId = response.path("draft").path("id").asText();
        if (!versionId.isBlank()) {
            versionIds.add(versionId);
        }
        return response;
    }

    private int translationRows(String entityId) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM content_translation WHERE entity_id = ?",
                Integer.class, entityId);
        return count == null ? 0 : count;
    }

    @BeforeEach
    void pinLiveLanguages() {
        for (String code : List.of("es", "fr", "ar")) {
            var rows = jdbc.queryForList(
                    "SELECT status, active FROM platform_languages WHERE code = ?", code);
            if (rows.isEmpty()) {
                absentLanguages.add(code);
                jdbc.update("""
                        INSERT INTO platform_languages
                            (code, native_name, direction, active,
                             is_default, sort_order, status, created_at, updated_at, version)
                        VALUES (?, ?, 'ltr', TRUE, FALSE, 1, 'LIVE',
                                UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                        """, code, code);
            } else {
                priorLanguageState.put(code,
                        rows.get(0).get("status") + ":" + rows.get(0).get("active"));
                jdbc.update("UPDATE platform_languages SET status = 'LIVE', active = TRUE "
                        + "WHERE code = ?", code);
            }
            // The gate only counts a LIVE language once a reviewed translation
            // exists somewhere; seed one probe row per language.
            jdbc.update("""
                    INSERT INTO content_translation
                        (id, entity_type, entity_id, field_name, lang, body, origin, status,
                         source_lang, created_at, updated_at)
                    VALUES (?, 'CATEGORY', ?, 'name', ?, 'probe', 'AUTHORED', 'REVIEWED', 'en',
                            CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                    """, UUID.randomUUID().toString(), probeEntityId, code);
        }
    }

    @AfterEach
    void cleanup() {
        jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", probeEntityId);
        for (String code : absentLanguages) {
            try {
                jdbc.update("DELETE FROM platform_languages WHERE code = ?", code);
            } catch (RuntimeException ignored) {
            }
        }
        absentLanguages.clear();
        priorLanguageState.forEach((code, state) -> {
            String[] parts = state.split(":");
            try {
                jdbc.update("UPDATE platform_languages SET status = ?, active = ? WHERE code = ?",
                        parts[0], Boolean.parseBoolean(parts[1]), code);
            } catch (RuntimeException ignored) {
            }
        });
        priorLanguageState.clear();
        for (String versionId : versionIds) {
            jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", versionId);
            jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", versionId);
            jdbc.update("DELETE FROM platform_category_versions WHERE id = ?", versionId);
        }
        for (String categoryId : categoryIds) {
            jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", categoryId);
            jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", categoryId);
            jdbc.update("DELETE FROM platform_category_versions WHERE category_id = ?", categoryId);
            jdbc.update("DELETE FROM platform_categories WHERE id = ?", categoryId);
        }
    }

    @Test
    void editWritesDraftAndLeavesActiveRowUntouched() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat, "ED", true);
        String activeName = jdbc.queryForObject(
                "SELECT name FROM platform_categories WHERE id = ?", String.class, categoryId);

        JsonNode response = saveDraft(plat, categoryId, "Draft name ED", null);

        assertEquals(activeName, response.path("name").asText(), response.toString());
        assertEquals("Draft name ED", response.path("draft").path("name").asText());
        assertEquals("DRAFT", response.path("draft").path("status").asText());
        assertEquals(activeName, jdbc.queryForObject(
                "SELECT name FROM platform_categories WHERE id = ?", String.class, categoryId));
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_category_versions WHERE category_id = ?",
                Integer.class, categoryId));

        JsonNode detail = json("GET", "/api/v1/platform/master/categories/" + categoryId,
                plat, null);
        assertEquals("Draft name ED", detail.path("draft").path("name").asText());

        expectProblem("CATEGORY_DRAFT_EXISTS", 409, () -> raw("POST",
                "/api/v1/platform/master/categories/" + categoryId + "/versions", plat, null));
    }

    @Test
    void discardRemovesDraftAndItsOverlays() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat, "DC", true);
        JsonNode response = saveDraft(plat, categoryId, "Discard name DC",
                Map.of("name", Map.of("ar", "نسخة مسودة")));
        String versionId = response.path("draft").path("id").asText();
        assertTrue(translationRows(versionId) > 0);

        ResponseEntity<String> discarded = raw("DELETE",
                "/api/v1/platform/master/categories/" + categoryId
                        + "/versions/" + versionId, plat, null);
        assertEquals(204, discarded.getStatusCode().value());

        JsonNode detail = json("GET", "/api/v1/platform/master/categories/" + categoryId,
                plat, null);
        assertTrue(detail.path("draft").isMissingNode() || detail.path("draft").isNull(),
                detail.toString());
        assertEquals(0, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_category_versions WHERE category_id = ?",
                Integer.class, categoryId));
        assertEquals(0, translationRows(versionId));
        expectProblem("NOT_FOUND", 404, () -> raw("DELETE",
                "/api/v1/platform/master/categories/" + categoryId
                        + "/versions/" + versionId, plat, null));
    }

    @Test
    void blockedActivationReturnsStructuredProblemAndKeepsDraft() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat, "AB", true);
        String activeName = jdbc.queryForObject(
                "SELECT name FROM platform_categories WHERE id = ?", String.class, categoryId);
        String versionId = saveDraft(plat, categoryId, "Blocked name AB", null)
                .path("draft").path("id").asText();

        try {
            raw("PUT", "/api/v1/platform/master/categories/" + categoryId, plat,
                    Map.of("name", "Blocked name AB", "status", "ACTIVE"));
            fail("activation without reviewed overlays must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(409, e.getStatusCode().value(), e.getResponseBodyAsString());
            JsonNode problem = read(e.getResponseBodyAsString());
            assertEquals("TRANSLATION_REVIEW_REQUIRED", problem.path("code").asText());
            JsonNode errors = problem.path("errors");
            assertTrue(errors.isArray() && !errors.isEmpty(), problem.toString());
            Set<String> languages = new HashSet<>();
            for (JsonNode issue : errors) {
                assertEquals("name", issue.path("field").asText());
                assertFalse(issue.path("lang").asText().isBlank(), issue.toString());
                assertFalse(issue.path("reason").asText().isBlank(), issue.toString());
                assertFalse(issue.path("nextAction").asText().isBlank(), issue.toString());
                languages.add(issue.path("lang").asText());
            }
            assertTrue(languages.containsAll(List.of("ar", "es", "fr")), languages.toString());
        }

        // The edit is not stranded: the draft survives the blocked activation.
        assertEquals("DRAFT", jdbc.queryForObject(
                "SELECT status FROM platform_category_versions WHERE id = ?",
                String.class, versionId));
        assertEquals(activeName, jdbc.queryForObject(
                "SELECT name FROM platform_categories WHERE id = ?", String.class, categoryId));
    }

    @Test
    void activationWithReviewedOverlaysPromotesDraft() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat, "PR", true);
        String versionId = saveDraft(plat, categoryId, "Promoted name PR", null)
                .path("draft").path("id").asText();

        for (String lang : List.of("ar", "es", "fr")) {
            jdbc.update("""
                    INSERT INTO content_translation
                        (id, entity_type, entity_id, field_name, lang, body, origin, status,
                         source_lang, source_hash, created_at, updated_at)
                    VALUES (?, 'CATEGORY', ?, 'name', ?, 'Reviewed PR', 'AUTHORED', 'REVIEWED',
                            'en', NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                    ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Reviewed PR',
                        source_hash = NULL, updated_at = CURRENT_TIMESTAMP
                    """, UUID.randomUUID().toString(), versionId, lang);
        }

        JsonNode activated = json("POST", "/api/v1/platform/master/categories/"
                + categoryId + "/versions/" + versionId + "/activate", plat, null);

        assertEquals("Promoted name PR", activated.path("name").asText(), activated.toString());
        assertTrue(activated.path("draft").isMissingNode() || activated.path("draft").isNull());
        assertEquals("Promoted name PR", jdbc.queryForObject(
                "SELECT name FROM platform_categories WHERE id = ?", String.class, categoryId));
        assertEquals("ACTIVE", jdbc.queryForObject(
                "SELECT status FROM platform_category_versions WHERE id = ?",
                String.class, versionId));
        assertEquals(1, jdbc.queryForObject("""
                SELECT COUNT(*) FROM content_translation
                WHERE entity_type = 'CATEGORY' AND entity_id = ? AND field_name = 'name'
                  AND lang = 'ar' AND status = 'REVIEWED'
                """, Integer.class, categoryId));
    }

    @Test
    void retireAllowedForUnusedDraft() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat, "RT", true);
        String versionId = saveDraft(plat, categoryId, "Retire draft RT", null)
                .path("draft").path("id").asText();

        JsonNode retired = json("POST",
                "/api/v1/platform/master/categories/" + categoryId + "/retire", plat, null);

        assertEquals("RETIRED", retired.path("status").asText(), retired.toString());
        assertEquals(0, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_category_versions WHERE category_id = ?",
                Integer.class, categoryId));
        assertEquals(0, translationRows(versionId));
    }

    @Test
    void workshopAdminCannotEditCategoryRevisions() {
        String plat = tokenOf("platform@truereport.test");
        String workshop = tokenOf("admin.a@truereport.test");
        String categoryId = createCategory(plat, "TI", true);

        expectProblem("", 403, () -> raw("PUT",
                "/api/v1/platform/master/categories/" + categoryId, workshop,
                Map.of("name", "Cross tenant")));
        expectProblem("", 403, () -> raw("POST",
                "/api/v1/platform/master/categories/" + categoryId + "/versions",
                workshop, null));
    }
}
