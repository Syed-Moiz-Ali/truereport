package com.truereport.localization;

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

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FIX.4 / IMP-03: per-string generation writes exactly one
 * MACHINE/PENDING_REVIEW row (never auto-approved), is idempotent for a
 * current machine row, audits once, refuses REVIEWED rows with 409, and
 * never fans out to other languages/fields (no bulk defaults).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ContentTranslationGenerateTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private String categoryId;
    private String token;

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

    private ResponseEntity<String> postRaw(String path, Object body) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        return body == null ? req.retrieve().toEntity(String.class)
                : req.body(body).retrieve().toEntity(String.class);
    }

    private JsonNode post(String path, Object body) {
        return read(postRaw(path, body).getBody());
    }

    private JsonNode put(String path, Object body) {
        String out = client().put().uri(path).contentType(MediaType.APPLICATION_JSON)
                .header("Authorization", "Bearer " + token)
                .body(body).retrieve().body(String.class);
        return read(out);
    }

    private String translationStatus(String field, String lang) {
        return jdbc.query(
                "SELECT status FROM content_translation WHERE entity_type = 'CATEGORY' "
                        + "AND entity_id = ? AND field_name = ? AND lang = ?",
                (rs, i) -> rs.getString(1), categoryId, field, lang)
                .stream().findFirst().orElse(null);
    }

    private int auditCount() {
        Integer n = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE action_code = "
                        + "'TRANSLATION_GENERATED' AND entity_type = 'CATEGORY' AND entity_id = ?",
                Integer.class, categoryId);
        return n == null ? 0 : n;
    }

    private String generatePath(String field, String lang) {
        return "/api/v1/platform/i18n/content/CATEGORY/" + categoryId + "/" + field
                + "/" + lang + "/generate";
    }

    @Test
    void generateIsPerStringPendingAuditedIdempotentAndGuarded() {
        token = post("/api/v1/auth/login", Map.of(
                "email", "platform@truereport.test",
                "password", TestCredentials.devSeedPassword())).get("accessToken").asText();

        JsonNode category = post("/api/v1/platform/master/categories", Map.of(
                "code", "GEN" + RUN,
                "name", "Brake Inspection"));
        categoryId = category.get("id").asText();
        assertNotNull(categoryId);
        assertNull(translationStatus("name", "es"));

        // 1) Generate exactly one string -> MACHINE / PENDING_REVIEW, audited.
        JsonNode generated = post(generatePath("name", "es"), Map.of());
        assertEquals("name", generated.get("field").asText(), generated.toString());
        assertEquals("es", generated.get("lang").asText());
        // Fake-provider output, modulo any seeded glossary post-edit
        // (CI seeds glossary terms the local DB may not have).
        assertTrue(generated.get("body").asText().startsWith("[[es]] Brake "),
                generated.toString());
        assertEquals("MACHINE", generated.get("origin").asText());
        assertEquals("PENDING_REVIEW", generated.get("status").asText(),
                "generated output must never be auto-approved");
        assertEquals("fake", generated.get("provider").asText());
        assertEquals("PENDING_REVIEW", translationStatus("name", "es"));
        assertEquals(1, auditCount(), "generation must audit exactly once");

        // No bulk defaults: other languages/fields stay untouched.
        assertNull(translationStatus("name", "fr"));
        assertNull(translationStatus("name", "ar"));

        // 2) Idempotent repeat returns the same current row, no new audit.
        JsonNode repeated = post(generatePath("name", "es"), Map.of());
        assertEquals(generated.get("body").asText(), repeated.get("body").asText());
        assertEquals("PENDING_REVIEW", repeated.get("status").asText());
        Integer rows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM content_translation WHERE entity_type = 'CATEGORY' "
                        + "AND entity_id = ? AND field_name = 'name' AND lang = 'es'",
                Integer.class, categoryId);
        assertEquals(1, rows == null ? 0 : rows);
        assertEquals(1, auditCount(), "idempotent repeat must not re-audit or re-generate");

        // 3) The pending row approves through the normal review action.
        JsonNode approved = post("/api/v1/platform/i18n/content/CATEGORY/" + categoryId
                + "/name/review?lang=es", Map.of("action", "APPROVE"));
        assertEquals("REVIEWED", approved.get("status").asText());
        assertEquals("REVIEWED", translationStatus("name", "es"));

        // 4) REVIEWED rows refuse regeneration with 409.
        assertGenerateFails(generatePath("name", "es"), 409, "TRANSLATION_ALREADY_REVIEWED");

        // 5) A manually written (REVIEWED) row refuses generation too.
        put("/api/v1/platform/i18n/content/CATEGORY/" + categoryId
                + "/name?lang=fr", Map.of("body", "Inspection des freins"));
        assertEquals("REVIEWED", translationStatus("name", "fr"));
        assertGenerateFails(generatePath("name", "fr"), 409, "TRANSLATION_ALREADY_REVIEWED");

        // 6) Validation edges: default language 422, unknown field 422,
        // unknown entity 404.
        assertGenerateFails(generatePath("name", "en"), 422, "LANGUAGE_DEFAULT");
        assertGenerateFails(generatePath("nope", "es"), 422, "FIELD_NOT_TRANSLATABLE");
        assertGenerateFails("/api/v1/platform/i18n/content/CATEGORY/"
                + UUID.randomUUID() + "/name/es/generate", 404, "NOT_FOUND");
    }

    private void assertGenerateFails(String path, int status, String code) {
        try {
            postRaw(path, Map.of());
            fail("expected " + status + " " + code + " for " + path);
        } catch (HttpClientErrorException e) {
            assertEquals(status, e.getStatusCode().value(), e.getResponseBodyAsString());
            JsonNode body = read(e.getResponseBodyAsString());
            assertEquals(code, body.get("code").asText(), body.toString());
            assertTrue(body.hasNonNull("detail") || body.hasNonNull("title")
                    || body.hasNonNull("message"), body.toString());
        }
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                if (categoryId != null) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_categories WHERE id = ?", categoryId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
