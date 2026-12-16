package com.truereport.localization;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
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
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 mutation kills (localization): TranslationBacklogService —
 * backlog/coverage aggregation over every entity group for a fresh
 * language (all MISSING), default-language APPROVED derivation, upsert
 * guard matrix, and the upsert -> backlog visibility round-trip.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TranslationBacklogCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String FRESH_CODE = "zy";
    private static final String BASE = "/api/v1/platform/i18n";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> categoryIds = new ArrayList<>();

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

    private JsonNode group(JsonNode backlog, String entityType) {
        for (JsonNode g : backlog.path("groups")) {
            if (entityType.equals(g.path("entityType").asText())) {
                return g;
            }
        }
        return null;
    }

    private String createCategory(String plat) {
        JsonNode created = json("POST", "/api/v1/platform/master/categories", plat, Map.of(
                "code", "FX4BL" + RUN,
                "name", "Backlog fixture " + RUN));
        String id = created.get("id").asText();
        categoryIds.add(id);
        return id;
    }

    @Test
    void freshLanguageBacklogIsAllMissingAcrossGroups() {
        String plat = tokenOf("platform@truereport.test");
        jdbc.update("DELETE FROM platform_languages WHERE code = ?", FRESH_CODE);
        // L5-01 removed the language create endpoint; the registry row is the
        // only thing this backlog read needs.
        jdbc.update("""
                INSERT INTO platform_languages
                    (code, native_name, direction, active, is_default, sort_order,
                     status, created_at, updated_at, version)
                VALUES (?, 'Zytest', 'ltr', TRUE, FALSE, 99, 'LIVE',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """, FRESH_CODE);

        JsonNode backlog = json("GET", BASE + "/languages/" + FRESH_CODE + "/backlog", plat, null);
        assertEquals(FRESH_CODE, backlog.path("language").path("code").asText());
        assertEquals(0, backlog.path("approvedCount").asInt(), backlog.toString());
        assertEquals(0, backlog.path("coveragePercent").asInt());
        for (String type : List.of("CATEGORY", "ITEM", "OPTION_SET", "OPTION_VALUE",
                "TEMPLATE", "DOCUMENT_TYPE", "ISSUE_FIELD")) {
            JsonNode g = group(backlog, type);
            assertTrue(g != null && g.path("total").asInt() > 0,
                    type + " group present with required items: " + backlog.path("groups"));
            assertEquals(0, g.path("approved").asInt(), type + " has no approvals yet");
        }
        int summed = 0;
        for (JsonNode g : backlog.path("groups")) {
            summed += g.path("total").asInt();
        }
        assertEquals(backlog.path("totalRequired").asInt(), summed,
                "group totals sum to totalRequired (writing fresh-language items as MISSING)");

        JsonNode coverage = json("GET", BASE + "/coverage?language=" + FRESH_CODE, plat, null);
        assertTrue(coverage.path("byEntity").path("ITEM").path("total").asInt() > 0,
                coverage.toString());

        JsonNode english = json("GET", BASE + "/languages/en/backlog", plat, null);
        assertTrue(english.path("approvedCount").asInt() > 0,
                "default language derives APPROVED from present source text");
        JsonNode itemGroup = group(english, "ITEM");
        assertTrue(itemGroup != null && itemGroup.path("approved").asInt() > 0,
                english.toString());

        expectFail("LANGUAGE_UNKNOWN", 422,
                () -> raw("GET", BASE + "/languages/qq/backlog", plat, null));
    }

    @Test
    void upsertGuardsAndBacklogVisibility() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat);
        String path = BASE + "/translations";

        expectFail("TRANSLATION_ENTITY_INVALID", 422, () -> raw("PUT", path, plat, Map.of(
                "entityType", "BOGUS", "entityId", categoryId, "field", "name",
                "language", "es", "text", "x")));
        expectFail("TRANSLATION_FIELD_INVALID", 422, () -> raw("PUT", path, plat, Map.of(
                "entityType", "CATEGORY", "entityId", categoryId, "field", "bogus",
                "language", "es", "text", "x")));
        expectFail("LANGUAGE_UNKNOWN", 422, () -> raw("PUT", path, plat, Map.of(
                "entityType", "CATEGORY", "entityId", categoryId, "field", "name",
                "language", "xx", "text", "x")));
        expectFail("NOT_FOUND", 404, () -> raw("PUT", path, plat, Map.of(
                "entityType", "CATEGORY", "entityId", UUID.randomUUID().toString(),
                "field", "name", "language", "es", "text", "x")));
        expectFail("TRANSLATION_TEXT_REQUIRED", 422, () -> raw("PUT", path, plat, Map.of(
                "entityType", "CATEGORY", "entityId", categoryId, "field", "name",
                "language", "es", "text", " ")));
        expectFail("TRANSLATION_STATUS_INVALID", 422, () -> raw("PUT", path, plat, Map.of(
                "entityType", "CATEGORY", "entityId", categoryId, "field", "name",
                "language", "es", "text", "x", "status", "BOGUS")));
        expectFail("TRANSLATION_SOURCE_INVALID", 422, () -> raw("PUT", path, plat, Map.of(
                "entityType", "CATEGORY", "entityId", categoryId, "field", "name",
                "language", "en", "text", "x")));

        JsonNode upserted = json("PUT", path, plat, Map.of(
                "entityType", "CATEGORY", "entityId", categoryId, "field", "name",
                "language", "es", "text", "Nombre FX4", "status", "APPROVED"));
        assertEquals("Nombre FX4", upserted.path("text").asText(), upserted.toString());
        assertEquals("APPROVED", upserted.path("status").asText());

        JsonNode backlog = json("GET", BASE + "/languages/es/backlog", plat, null);
        JsonNode cats = group(backlog, "CATEGORY");
        assertTrue(cats != null && cats.toString().contains("Nombre FX4"),
                "upserted overlay is visible in the es backlog: " + cats);
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.update("DELETE FROM platform_languages WHERE code = ?", FRESH_CODE);
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String cid : categoryIds) {
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", cid);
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
