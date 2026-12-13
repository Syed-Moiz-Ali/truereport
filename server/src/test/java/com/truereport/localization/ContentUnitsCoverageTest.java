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

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (localization read side): ContentUnitsService — canonical
 * unit inventory for a target language across entity groups, entity-type
 * and filter validation, missing-only mode, free-text search over source
 * and translated bodies, and paging bounds.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ContentUnitsCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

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

    private String unitsPath(String query) {
        return "/api/v1/platform/i18n/content/units?" + query;
    }

    @Test
    void inventoryFiltersPagingAndValidation() {
        String plat = tokenOf("platform@truereport.test");

        JsonNode all = json("GET", unitsPath("lang=es"), plat, null);
        assertEquals("es", all.path("lang").asText());
        assertTrue(all.path("total").asInt() > 0, all.toString().substring(0, 200));
        assertTrue(all.path("items").size() <= 50);

        JsonNode categories = json("GET",
                unitsPath("lang=es&entityType=category&size=100"), plat, null);
        assertTrue(categories.path("total").asInt() > 0);
        for (JsonNode unit : categories.path("items")) {
            assertEquals("CATEGORY", unit.path("entityType").asText(), unit.toString());
        }

        expectFail("ENTITY_TYPE_UNKNOWN", 422, () -> raw("GET",
                unitsPath("lang=es&entityType=BOGUS_TYPE"), plat, null));
        expectFail("FILTER_INVALID", 422, () -> raw("GET",
                unitsPath("lang=es&filter=bogus"), plat, null));

        JsonNode missing = json("GET",
                unitsPath("lang=es&entityType=CATEGORY&filter=missing&size=100"), plat, null);
        for (JsonNode unit : missing.path("items")) {
            assertNullText(unit);
        }

        JsonNode page0 = json("GET",
                unitsPath("lang=es&entityType=CATEGORY&page=0&size=2"), plat, null);
        JsonNode page1 = json("GET",
                unitsPath("lang=es&entityType=CATEGORY&page=1&size=2"), plat, null);
        assertEquals(page0.path("total").asInt(), page1.path("total").asInt());
        assertEquals(1, page1.path("page").asInt());
        assertTrue(page0.path("items").size() <= 2 && page1.path("items").size() <= 2);

        JsonNode beyond = json("GET",
                unitsPath("lang=es&entityType=CATEGORY&page=9999&size=2"), plat, null);
        assertEquals(0, beyond.path("items").size());
        assertEquals(page0.path("total").asInt(), beyond.path("total").asInt());

        String wsA = tokenOf("admin.a@truereport.test");
        expectFail("FORBIDDEN", 403, () -> raw("GET", unitsPath("lang=es"), wsA, null));
    }

    private void assertNullText(JsonNode unit) {
        assertTrue(unit.get("text") == null || unit.get("text").isNull(),
                "missing filter returns only untranslated units: " + unit);
    }

    @Test
    void searchMatchesSourceAndTranslatedBodies() {
        String plat = tokenOf("platform@truereport.test");
        String needle = "needlezz" + RUN;

        JsonNode created = json("POST", "/api/v1/platform/master/categories", plat, Map.of(
                "code", "FX4CU" + RUN,
                "name", "Qorvaxunique fixture " + RUN));
        String categoryId = created.get("id").asText();
        categoryIds.add(categoryId);
        jdbc.update("""
                INSERT INTO content_translation
                    (id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at)
                VALUES (?, 'CATEGORY', ?, 'name', 'es', ?, 'AUTHORED', 'REVIEWED', 'en',
                        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                ON DUPLICATE KEY UPDATE body = VALUES(body), status = 'REVIEWED'
                """, UUID.randomUUID().toString(), categoryId, "Texto " + needle);

        JsonNode bySource = json("GET", unitsPath(
                "lang=es&entityType=CATEGORY&query=Qorvaxunique"), plat, null);
        assertTrue(bySource.path("total").asInt() >= 1, bySource.toString());
        assertTrue(bySource.toString().contains(categoryId), bySource.toString());

        JsonNode byTranslated = json("GET", unitsPath(
                "lang=es&entityType=CATEGORY&query=" + needle), plat, null);
        assertTrue(byTranslated.path("total").asInt() >= 1, byTranslated.toString());
        boolean found = false;
        for (JsonNode unit : byTranslated.path("items")) {
            if (unit.path("text").asText("").contains(needle)) {
                found = true;
                assertEquals("REVIEWED", unit.path("status").asText());
                assertEquals("AUTHORED", unit.path("origin").asText());
            }
        }
        assertTrue(found, "translated-body search surfaces the seeded row");

        // The translated unit drops out of the missing-only inventory.
        JsonNode missing = json("GET",
                unitsPath("lang=es&entityType=CATEGORY&filter=missing&query=Qorvaxunique"),
                plat, null);
        assertTrue(!missing.toString().contains("\"text\":\"Texto " + needle + "\""),
                missing.toString());
    }

    // Fresh CI databases seed only 'en' as LIVE; the translation gates
    // behave differently with es/fr/ar LIVE. Pin them for this class and
    // restore the prior state afterwards so local and CI runs agree.
    private final java.util.Map<String, String> priorLanguageState = new java.util.LinkedHashMap<>();
    private final java.util.Set<String> absentLanguages = new java.util.HashSet<>();
    private final String probeEntityId = java.util.UUID.randomUUID().toString();

    @org.junit.jupiter.api.BeforeEach
    void ensureLiveLanguages() {
        for (String code : List.of("es", "fr", "ar")) {
            var rows = jdbc.queryForList(
                    "SELECT status, active FROM platform_languages WHERE code = ?", code);
            if (rows.isEmpty()) {
                absentLanguages.add(code);
                jdbc.update("""
                        INSERT INTO platform_languages
                            (code, name_en, name_ar, native_name, direction, active,
                             is_default, sort_order, status, created_at, updated_at, version)
                        VALUES (?, ?, ?, ?, 'ltr', TRUE, FALSE, 1, 'LIVE',
                                UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                        """, code, code, code, code);
            } else {
                priorLanguageState.put(code,
                        rows.get(0).get("status") + ":" + rows.get(0).get("active"));
                jdbc.update("UPDATE platform_languages SET status = 'LIVE', active = TRUE "
                        + "WHERE code = ?", code);
            }
            // The gate only counts a LIVE language once it has a reviewed
            // translation somewhere; seed one probe row per language.
            jdbc.update("""
                    INSERT INTO content_translation
                        (id, entity_type, entity_id, field_name, lang, body, origin, status,
                         source_lang, created_at, updated_at)
                    VALUES (?, 'CATEGORY', ?, 'name', ?, 'probe', 'AUTHORED', 'REVIEWED', 'en',
                            CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                    """, java.util.UUID.randomUUID().toString(), probeEntityId, code);
        }
    }

    private void restoreLanguages() {
        try {
            jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", probeEntityId);
        } catch (RuntimeException ignored) {
        }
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
                        parts[0], Boolean.parseBoolean(parts[1].toString()), code);
            } catch (RuntimeException ignored) {
            }
        });
        priorLanguageState.clear();
    }

    @AfterEach
    void cleanup() {
        restoreLanguages();
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String cid : categoryIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", cid);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", cid);
                    jdbc.update("DELETE FROM platform_categories WHERE id = ?", cid);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
