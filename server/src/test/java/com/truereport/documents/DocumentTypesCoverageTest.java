package com.truereport.documents;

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
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (documents) + R0-01: DocumentTypeService lifecycle. Creates are
 * frozen (the platform-managed set is complete) while update, the activation
 * overlay gate, retire, reorder and the localized list stay available.
 * Fixtures are seeded directly because the create endpoint no longer writes.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class DocumentTypesCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> ids = new ArrayList<>();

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

    private void expectFailContaining(String fragment, Runnable action) {
        try {
            action.run();
            fail("expected failure containing " + fragment);
        } catch (HttpClientErrorException e) {
            assertTrue(e.getResponseBodyAsString().contains(fragment),
                    e.getStatusCode() + " " + e.getResponseBodyAsString());
        }
    }

    /** Seeds one document type row and returns its id (cleaned up afterwards). */
    private String seed(String code, String status, boolean required, int sortOrder) {
        String id = UUID.randomUUID().toString();
        String normalized = code.toUpperCase(Locale.ROOT);
        jdbc.update("""
                INSERT INTO platform_document_types
                    (id, code, name, status, is_required, sort_order,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, ?, ?, ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """, id, normalized, "Fixture doc " + normalized, status, required, sortOrder);
        ids.add(id);
        return id;
    }

    @Test
    void createsAreFrozenAndTheManagedSetStaysReadable() {
        String plat = tokenOf("platform@truereport.test");
        String seededId = seed("FX4SEED" + RUN, "ACTIVE", true, 10);
        String seededCode = jdbc.queryForObject(
                "SELECT code FROM platform_document_types WHERE id = ?", String.class, seededId);

        expectFail("DOCUMENT_TYPE_CREATES_FROZEN", 409, () -> raw("POST",
                "/api/v1/platform/document-types", plat,
                Map.of("code", "FX4NEW" + RUN, "name", "New fixture doc")));
        // The freeze rule wins over the old duplicate-code check.
        expectFail("DOCUMENT_TYPE_CREATES_FROZEN", 409, () -> raw("POST",
                "/api/v1/platform/document-types", plat,
                Map.of("code", seededCode, "name", "Duplicate fixture doc")));

        String wsA = tokenOf("admin.a@truereport.test");
        expectFail("FORBIDDEN", 403, () -> raw("GET", "/api/v1/platform/document-types", wsA, null));

        JsonNode list = json("GET", "/api/v1/platform/document-types", plat, null);
        assertTrue(list.toString().contains(seededCode), list.toString());
    }

    @Test
    void updateActivateGateDeactivateRetireReorder() {
        String plat = tokenOf("platform@truereport.test");
        String draftCode = ("FX4UD" + RUN).toUpperCase(Locale.ROOT);
        String draftId = seed(draftCode, "DRAFT", false, 20);
        String activeId = seed("FX4UA" + RUN, "ACTIVE", true, 21);

        JsonNode renamed = json("PUT", "/api/v1/platform/document-types/" + draftId, plat,
                Map.of("name", "Renamed fixture doc", "required", true, "sortOrder", 9));
        assertEquals("Renamed fixture doc", renamed.path("name").asText());
        assertEquals(9, renamed.path("sortOrder").asInt());
        assertEquals(true, renamed.path("required").asBoolean());

        expectFailContaining("TRANSLATION", () -> raw("PUT",
                "/api/v1/platform/document-types/" + draftId, plat, Map.of("active", true)));
        expectFail("NOT_FOUND", 404, () -> raw("PUT",
                "/api/v1/platform/document-types/" + UUID.randomUUID(), plat,
                Map.of("name", "Ghost")));

        JsonNode deactivated = json("PUT", "/api/v1/platform/document-types/" + activeId, plat,
                Map.of("active", false));
        assertEquals("RETIRED", deactivated.path("status").asText(), deactivated.toString());

        JsonNode retired = json("POST",
                "/api/v1/platform/document-types/" + draftId + "/retire", plat, null);
        assertEquals("RETIRED", retired.path("status").asText(), retired.toString());
        expectFail("NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/platform/document-types/" + UUID.randomUUID() + "/retire", plat, null));

        String firstCode = ("FX4R1" + RUN).toUpperCase(Locale.ROOT);
        String first = seed(firstCode, "DRAFT", false, 30);
        String second = seed("FX4R2" + RUN, "DRAFT", false, 31);
        JsonNode reordered = json("PUT", "/api/v1/platform/document-types/reorder", plat,
                Map.of("orderedIds", List.of(second, first, draftId, activeId)));
        String text = reordered.toString();
        assertTrue(text.indexOf(second) < text.indexOf(first), "reorder reflected in list");

        // Localized list branch (Accept-Language fr) still returns the rows.
        String frBody = client().get().uri("/api/v1/platform/document-types")
                .header("Authorization", "Bearer " + plat)
                .header("Accept-Language", "fr")
                .retrieve().body(String.class);
        assertTrue(frBody.contains(firstCode), frBody.substring(0, 300));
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
                for (String id : ids) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", id);
                    jdbc.update("DELETE FROM platform_document_types WHERE id = ?", id);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
