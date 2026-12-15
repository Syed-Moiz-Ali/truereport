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

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (i18n): TranslationGlossaryService via HTTP — create
 * (validation matrix + duplicate conflict), list filters, partial
 * updates (blank keeps existing, duplicate-on-update conflict), and
 * delete lifecycle.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TranslationGlossaryCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String BASE = "/api/v1/platform/i18n/glossary";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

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

    private Map<String, Object> entry(String term, String translation) {
        Map<String, Object> body = new java.util.LinkedHashMap<>();
        body.put("sourceLang", "en");
        body.put("targetLang", "es");
        body.put("term", term);
        body.put("translation", translation);
        body.put("caseSensitive", false);
        body.put("locked", true);
        return body;
    }

    @Test
    void crudValidationAndDuplicates() {
        String plat = tokenOf("platform@truereport.test");
        String term = "FX4TERM" + RUN;

        JsonNode created = json("POST", BASE, plat, entry(term, "Término FX4"));
        assertEquals(term, created.path("term").asText());
        assertEquals(true, created.path("locked").asBoolean());
        String id = created.path("id").asText();

        expectFail("GLOSSARY_EXISTS", 409,
                () -> raw("POST", BASE, plat, entry(term, "Otro")));
        expectFail("GLOSSARY_INVALID", 422,
                () -> raw("POST", BASE, plat, entry(" ", "x")));
        Map<String, Object> noTranslation = entry("FX4OTHER" + RUN, " ");
        expectFail("GLOSSARY_INVALID", 422, () -> raw("POST", BASE, plat, noTranslation));
        Map<String, Object> sameLanguage = entry("FX4SAME" + RUN, "x");
        sameLanguage.put("targetLang", "en");
        expectFail("GLOSSARY_INVALID", 422, () -> raw("POST", BASE, plat, sameLanguage));
        Map<String, Object> badLanguage = entry("FX4BAD" + RUN, "x");
        badLanguage.put("targetLang", "xx");
        expectFail("GLOSSARY_INVALID", 422, () -> raw("POST", BASE, plat, badLanguage));
        Map<String, Object> noLanguage = entry("FX4NL" + RUN, "x");
        noLanguage.put("sourceLang", " ");
        expectFail("GLOSSARY_INVALID", 422, () -> raw("POST", BASE, plat, noLanguage));

        JsonNode listed = json("GET", BASE + "?sourceLang=en&targetLang=es", plat, null);
        assertTrue(listed.toString().contains(term), listed.toString());
        JsonNode otherPair = json("GET", BASE + "?sourceLang=fr&targetLang=es", plat, null);
        assertTrue(!otherPair.toString().contains(term));

        // Partial update: blank term/translation keep the stored values.
        JsonNode updated = json("PUT", BASE + "/" + id, plat,
                Map.of("term", " ", "translation", "Nueva traducción"));
        assertEquals(term, updated.path("term").asText());
        assertEquals("Nueva traducción", updated.path("translation").asText());
        assertEquals(true, updated.path("locked").asBoolean(), "null flags keep stored values");

        expectFail("NOT_FOUND", 404, () -> raw("PUT", BASE + "/" + UUID.randomUUID(), plat,
                Map.of("translation", "x")));

        JsonNode second = json("POST", BASE, plat, entry("FX4SECOND" + RUN, "Segundo"));
        expectFail("GLOSSARY_EXISTS", 409, () -> raw("PUT",
                BASE + "/" + second.path("id").asText(), plat, Map.of("term", term)));

        ResponseEntity<String> deleted = raw("DELETE", BASE + "/" + id, plat, null);
        assertEquals(204, deleted.getStatusCode().value());
        expectFail("NOT_FOUND", 404, () -> raw("DELETE", BASE + "/" + id, plat, null));

        String wsA = tokenOf("admin.a@truereport.test");
        expectFail("FORBIDDEN", 403, () -> raw("GET", BASE, wsA, null));
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.update("DELETE FROM translation_glossary WHERE term LIKE ?", "%" + RUN + "%");
        } catch (RuntimeException ignored) {
        }
    }
}
