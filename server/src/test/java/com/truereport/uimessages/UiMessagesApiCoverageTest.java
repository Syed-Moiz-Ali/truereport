package com.truereport.uimessages;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.core.io.ClassPathResource;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.io.InputStream;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (uimessages): UiMessageService manifest/bundle/cache headers
 * over the public permitAll routes — per-client namespaces, canonical
 * namespace ordering, invalid client/namespace/language guards, English
 * fill-in merging for partially translated languages, RTL direction for
 * Arabic, legacy delegate routes, and per-app coverage counts.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class UiMessagesApiCoverageTest {

    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private UiMessageService uiMessageService;
    @Autowired
    private JdbcTemplate jdbc;

    @LocalServerPort
    private int port;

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

    private ResponseEntity<String> rawGet(String path) {
        return client().get().uri(path).retrieve().toEntity(String.class);
    }

    private JsonNode json(String path) {
        return read(rawGet(path).getBody());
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

    private Map<String, String> classpathCatalog(String relative) throws Exception {
        try (InputStream in = new ClassPathResource("i18n/" + relative).getInputStream()) {
            return objectMapper.readValue(in, new TypeReference<Map<String, String>>() {
            });
        }
    }

    private List<String> languageCodes(JsonNode manifest) {
        List<String> codes = new ArrayList<>();
        for (JsonNode language : manifest.path("languages")) {
            codes.add(language.path("code").asText());
        }
        return codes;
    }

    // Fresh CI databases seed only 'en' as LIVE; the manifest lists LIVE
    // languages from the DB. Pin es/fr/ar LIVE for this class and restore.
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

    @org.junit.jupiter.api.AfterEach
    void restoreLanguages() {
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

    @Test
    void manifestForEveryClientWithNamespacesAndDirections() {
        for (String clientName : List.of("platform_admin", "workshop_admin", "technician")) {
            JsonNode manifest = json("/api/v1/i18n/ui-messages/" + clientName + "/manifest");
            assertEquals("en", manifest.path("defaultLanguage").asText());
            assertEquals(clientName, manifest.path("client").asText());
            assertEquals(List.of("common", clientName),
                    objectMapper.convertValue(manifest.path("namespaces"),
                            new TypeReference<List<String>>() {
                            }));
            List<String> codes = languageCodes(manifest);
            assertTrue(codes.contains("en") && codes.contains("es") && codes.contains("ar"),
                    clientName + " languages: " + codes);
            for (JsonNode language : manifest.path("languages")) {
                assertTrue(language.path("version").asInt() >= 1, language.toString());
                if ("ar".equals(language.path("code").asText())) {
                    assertEquals("rtl", language.path("direction").asText());
                }
            }
        }

        JsonNode onlyClient = json("/api/v1/i18n/ui-messages/technician/manifest?namespaces=technician");
        assertEquals(List.of("technician"),
                objectMapper.convertValue(onlyClient.path("namespaces"),
                        new TypeReference<List<String>>() {
                        }));

        JsonNode reordered = json("/api/v1/i18n/ui-messages/technician/manifest"
                + "?namespaces=technician,common");
        assertEquals(List.of("common", "technician"),
                objectMapper.convertValue(reordered.path("namespaces"),
                        new TypeReference<List<String>>() {
                        }), "canonical common-first order regardless of request order");

        ResponseEntity<String> response = rawGet("/api/v1/i18n/ui-messages/technician/manifest");
        assertTrue(response.getHeaders().getCacheControl() != null
                && response.getHeaders().getCacheControl().contains("no-store"),
                "manifest is never cacheable: " + response.getHeaders().getCacheControl());
    }

    @Test
    void bundleMergingFallbacksAndGuards() throws Exception {
        JsonNode spanish = json("/api/v1/i18n/ui-messages/technician/bundle?lang=es");
        assertEquals("es", spanish.path("language").asText());
        assertEquals("en", spanish.path("fallbackLanguage").asText());
        JsonNode messages = spanish.path("messages");
        assertTrue(messages.size() > 10, "bundle has content: " + messages.size());

        // English fill-in: a key present only in the English common catalog
        // must arrive in the Spanish bundle with the English text.
        Map<String, String> enCommon = classpathCatalog("common/en.json");
        Map<String, String> esCommon = classpathCatalog("common/es.json");
        String enOnlyKey = enCommon.keySet().stream()
                .filter(k -> !esCommon.containsKey(k)).findFirst().orElse(null);
        if (enOnlyKey != null) {
            assertEquals(enCommon.get(enOnlyKey), messages.path(enOnlyKey).asText(),
                    "missing translations fall back to English");
        } else {
            assertFalse(messages.isEmpty());
        }

        JsonNode defaulted = json("/api/v1/i18n/ui-messages/technician/bundle");
        assertEquals("en", defaulted.path("language").asText(), "no lang defaults to English");

        JsonNode arabic = json("/api/v1/i18n/ui-messages/workshop_admin/bundle?lang=AR");
        assertEquals("ar", arabic.path("language").asText(), "lang is case-normalized");
        assertTrue(arabic.path("catalogs").has("common"));

        JsonNode legacy = json("/api/v1/i18n/ui-messages/bundle?lang=fr");
        assertEquals("platform_admin", legacy.path("client").asText(), "legacy route delegates");
        assertEquals("fr", legacy.path("language").asText());
        JsonNode legacyManifest = json("/api/v1/i18n/ui-messages/manifest");
        assertEquals("platform_admin", legacyManifest.path("client").asText());
    }

    @Test
    void guardsForUnknownClientNamespaceAndLanguage() {
        expectFail("NOT_FOUND", 404, () -> rawGet("/api/v1/i18n/ui-messages/bogus_client/manifest"));
        expectFail("NOT_FOUND", 404, () -> rawGet("/api/v1/i18n/ui-messages/bogus_client/bundle"));
        expectFail("UI_MESSAGE_NAMESPACE_INVALID", 422,
                () -> rawGet("/api/v1/i18n/ui-messages/technician/manifest?namespaces=bogus"));
        expectFail("UI_MESSAGE_NAMESPACE_INVALID", 422,
                () -> rawGet("/api/v1/i18n/ui-messages/technician/bundle?lang=es&namespaces=workshop_admin"));
        expectFail("NOT_FOUND", 404,
                () -> rawGet("/api/v1/i18n/ui-messages/technician/bundle?lang=xx"));
    }

    @Test
    void appCoverageCountsPerNamespace() {
        List<UiMessageService.AppCoverage> spanish = uiMessageService.appCoverage("es");
        assertEquals(4, spanish.size(), "common + three clients");
        for (UiMessageService.AppCoverage row : spanish) {
            assertTrue(row.total() > 0, row.toString());
            assertTrue(row.translated() >= 0 && row.translated() <= row.total(), row.toString());
        }
        assertEquals("common", spanish.get(0).app());

        List<UiMessageService.AppCoverage> english = uiMessageService.appCoverage(null);
        for (UiMessageService.AppCoverage row : english) {
            assertEquals(row.total(), row.translated(), "default language is fully translated");
            assertTrue(row.catalog());
        }

        List<UiMessageService.AppCoverage> unknown = uiMessageService.appCoverage("xx");
        for (UiMessageService.AppCoverage row : unknown) {
            assertEquals(0, row.translated(), "unknown language has no catalog: " + row);
            assertFalse(row.catalog());
        }
        assertNotNull(uiMessageService.appCoverage("  ES  "));
    }
}
