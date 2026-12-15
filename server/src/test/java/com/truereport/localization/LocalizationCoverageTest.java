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
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (translations+gate): TranslationBacklogService upsert guards
 * and backlog/coverage aggregation, LocalizationService language
 * lifecycle (create SETUP → go-live gate refusal → retire), readiness
 * shapes, and role enforcement on the platform i18n surface.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class LocalizationCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String TEST_CODE = "zz";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private String categoryId;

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
        JsonNode created = json("POST", "/api/v1/platform/master/categories", plat, Map.of(
                "code", "FX4L" + RUN,
                "name", "Localization Fixture " + RUN));
        categoryId = created.get("id").asText();
        return categoryId;
    }

    @Test
    void upsertGuardsAndHappyPath() {
        String plat = tokenOf("platform@truereport.test");
        String cat = createCategory(plat);
        String base = "/api/v1/platform/i18n/translations";

        expectFail("TRANSLATION_ENTITY_INVALID", 422, () -> raw("PUT", base, plat,
                Map.of("entityType", "NOPE", "entityId", cat, "field", "name",
                        "language", "es", "text", "Hola")));
        expectFail("TRANSLATION_FIELD_INVALID", 422, () -> raw("PUT", base, plat,
                Map.of("entityType", "CATEGORY", "entityId", cat, "field", "nope",
                        "language", "es", "text", "Hola")));
        expectFail("LANGUAGE_UNKNOWN", 422, () -> raw("PUT", base, plat,
                Map.of("entityType", "CATEGORY", "entityId", cat, "field", "name",
                        "language", "xx", "text", "Hola")));
        expectFail("NOT_FOUND", 404, () -> raw("PUT", base, plat,
                Map.of("entityType", "CATEGORY", "entityId", UUID.randomUUID().toString(),
                        "field", "name", "language", "es", "text", "Hola")));
        expectFail("TRANSLATION_TEXT_REQUIRED", 422, () -> raw("PUT", base, plat,
                Map.of("entityType", "CATEGORY", "entityId", cat, "field", "name",
                        "language", "es", "text", " ")));
        expectFail("TRANSLATION_STATUS_INVALID", 422, () -> raw("PUT", base, plat,
                Map.of("entityType", "CATEGORY", "entityId", cat, "field", "name",
                        "language", "es", "text", "Hola", "status", "SIDEWAYS")));
        expectFail("TRANSLATION_SOURCE_INVALID", 422, () -> raw("PUT", base, plat,
                Map.of("entityType", "CATEGORY", "entityId", cat, "field", "name",
                        "language", "en", "text", "English overlay")));

        JsonNode upserted = json("PUT", base, plat,
                Map.of("entityType", "CATEGORY", "entityId", cat, "field", "name",
                        "language", "es", "text", "Categoría FX4", "status", "APPROVED"));
        assertEquals("APPROVED", upserted.path("status").asText());
        assertEquals("CATEGORY", upserted.path("entityType").asText());
        assertEquals("name", upserted.path("field").asText());
        assertEquals("Categoría FX4", upserted.path("text").asText());

        String dbText = jdbc.queryForObject(
                "SELECT body FROM platform_translations WHERE entity_type = 'CATEGORY' "
                        + "AND entity_id = ? AND field_name = 'name' AND lang = 'es'",
                String.class, cat);
        assertEquals("Categoría FX4", dbText);
        Integer audits = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE action_code = 'TRANSLATION_UPSERTED' "
                        + "AND entity_id = ?", Integer.class, cat);
        assertTrue(audits != null && audits >= 1);

        // Workshop admins cannot write translations (platform-only surface).
        String wsA = tokenOf("admin.a@truereport.test");
        expectFail("FORBIDDEN", 403, () -> raw("PUT", base, wsA,
                Map.of("entityType", "CATEGORY", "entityId", cat, "field", "name",
                        "language", "es", "text", "Nope")));
    }

    @Test
    void backlogCoverageAndReadinessReads() {
        String plat = tokenOf("platform@truereport.test");
        String cat = createCategory(plat);
        json("PUT", "/api/v1/platform/i18n/translations", plat,
                Map.of("entityType", "CATEGORY", "entityId", cat, "field", "name",
                        "language", "es", "text", "Categoría FX4", "status", "APPROVED"));

        JsonNode backlog = json("GET", "/api/v1/platform/i18n/languages/es/backlog", plat, null);
        assertTrue(backlog.path("groups").isArray(), backlog.toString());
        assertTrue(backlog.toString().contains("Categoría FX4"), backlog.toString());
        assertTrue(backlog.path("totalRequired").asInt() >= 1, backlog.toString());
        assertTrue(backlog.path("approvedCount").asInt() >= 1, backlog.toString());

        JsonNode coverage = json("GET", "/api/v1/platform/i18n/coverage?language=es", plat, null);
        assertEquals("es", coverage.path("language").asText());
        assertTrue(coverage.path("byEntity").isObject(), coverage.toString());

        JsonNode allCoverage = json("GET", "/api/v1/platform/i18n/coverage", plat, null);
        assertTrue(allCoverage.path("languages").isArray(), allCoverage.toString());
        assertTrue(allCoverage.path("namespaces").isObject(), allCoverage.toString());

        JsonNode readiness = json("GET", "/api/v1/platform/i18n/languages/es/readiness", plat, null);
        assertEquals("es", readiness.path("language").asText());
        assertTrue(readiness.path("readinessPercent").isNumber(), readiness.toString());
        assertTrue(readiness.path("content").isObject(), readiness.toString());
        assertTrue(readiness.path("blockers").isArray(), readiness.toString());

        expectFail("LANGUAGE_UNKNOWN", 422,
                () -> raw("GET", "/api/v1/platform/i18n/languages/xx/backlog", plat, null));
        expectFail("LANGUAGE_UNKNOWN", 422,
                () -> raw("GET", "/api/v1/platform/i18n/languages/xx/readiness", plat, null));
        expectFail("LANGUAGE_UNKNOWN", 422,
                () -> raw("GET", "/api/v1/platform/i18n/coverage?language=xx", plat, null));
    }

    @Test
    void languageLifecycleCreateGoLiveRefusalAndRetire() {
        // Deterministic starting state regardless of DB history: zz absent,
        // es present (the exists-conflict below needs it).
        jdbc.update("DELETE FROM platform_languages WHERE code = ?", TEST_CODE);
        jdbc.update("""
                INSERT INTO platform_languages
                    (code, native_name, direction, active, is_default,
                     sort_order, status, created_at, updated_at, version)
                VALUES ('es', 'Español', 'ltr', TRUE, FALSE, 2,
                        'LIVE', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                ON DUPLICATE KEY UPDATE status = 'LIVE', active = TRUE
                """);
        String plat = tokenOf("platform@truereport.test");
        String wsA = tokenOf("admin.a@truereport.test");

        // Invalid code shape → 422 LANGUAGE_INVALID.
        expectFail("LANGUAGE_INVALID", 422, () -> raw("POST", "/api/v1/platform/i18n/languages",
                plat, Map.of("code", "TOOLONGCODE", "nativeName", "Nope", "direction", "ltr")));
        // Default language cannot be created.
        expectFail("LANGUAGE_DEFAULT", 422, () -> raw("POST", "/api/v1/platform/i18n/languages",
                plat, Map.of("code", "en", "nativeName", "English", "direction", "ltr")));
        // Workshop admins cannot create languages.
        expectFail("FORBIDDEN", 403, () -> raw("POST", "/api/v1/platform/i18n/languages",
                wsA, Map.of("code", TEST_CODE, "nativeName", "Zztest", "direction", "ltr")));

        ResponseEntity<String> created = raw("POST", "/api/v1/platform/i18n/languages", plat,
                Map.of("code", TEST_CODE, "nativeName", "Zztest", "direction", "ltr"));
        assertEquals(201, created.getStatusCode().value());
        JsonNode createdBody = read(created.getBody());
        assertEquals("SETUP", createdBody.path("status").asText(), createdBody.toString());

        // Already-live language creation conflicts.
        expectFail("LANGUAGE_EXISTS", 409, () -> raw("POST", "/api/v1/platform/i18n/languages",
                plat, Map.of("code", "es", "nativeName", "Español", "direction", "ltr")));

        // Go-live is refused while readiness blockers remain.
        try {
            raw("POST", "/api/v1/platform/i18n/languages/" + TEST_CODE + "/go-live", plat, null);
            fail("go-live with blockers must be refused");
        } catch (HttpClientErrorException e) {
            assertTrue(e.getStatusCode().value() == 409 || e.getStatusCode().value() == 422,
                    e.getResponseBodyAsString());
        }

        JsonNode retired = json("DELETE", "/api/v1/platform/i18n/languages/" + TEST_CODE, plat, null);
        assertEquals("RETIRED", retired.path("status").asText());
        expectFail("LANGUAGE_DEFAULT", 422,
                () -> raw("DELETE", "/api/v1/platform/i18n/languages/en", plat, null));
        expectFail("NOT_FOUND", 404,
                () -> raw("DELETE", "/api/v1/platform/i18n/languages/qq", plat, null));

        JsonNode catalog = json("GET", "/api/v1/platform/i18n/languages/catalog", plat, null);
        assertTrue(catalog.isArray() && catalog.size() > 0, catalog.toString());
        assertTrue(catalog.toString().contains("\"code\":\"es\"")
                || catalog.toString().contains("\"code\": \"es\""), catalog.toString().substring(0, 300));

        JsonNode languages = json("GET", "/api/v1/platform/i18n/languages", plat, null);
        assertTrue(languages.toString().contains("\"es\""), languages.toString());
        assertNotNull(languages);
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                if (categoryId != null) {
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_categories WHERE id = ?", categoryId);
                }
                jdbc.update("DELETE FROM platform_languages WHERE code = ?", TEST_CODE);
                jdbc.update("DELETE FROM platform_translations WHERE lang = ? AND entity_id NOT IN "
                        + "(SELECT id FROM platform_categories)", TEST_CODE);
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
