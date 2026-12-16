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
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * L4-01 end to end: /i18n/me stays additive and carries the organisation
 * scope, the existing platform workshop update persists the org language
 * config, invalid codes are rejected atomically, and one organisation can
 * never affect another (the org is resolved from the workshop row, never the
 * request).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class OrganisationLanguageIntegrationTest {

    private static final String ADMIN_A = "admin.a@truereport.test";
    private static final String ADMIN_B = "admin.b@truereport.test";
    private static final String PLATFORM = "platform@truereport.test";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private com.truereport.identity.UserRepository users;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> touchedOrgIds = new java.util.ArrayList<>();

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private ResponseEntity<String> call(String method, String path, String token, Object body) {
        RestClient.RequestHeadersSpec<?> req;
        if ("GET".equals(method)) {
            req = client().get().uri(path);
        } else {
            RestClient.RequestBodySpec write = ("PUT".equals(method)
                    ? client().put().uri(path)
                    : client().post().uri(path)).contentType(MediaType.APPLICATION_JSON);
            if (body != null) write.body(body);
            req = write;
        }
        if (token != null) req.header("Authorization", "Bearer " + token);
        return req.exchange((request, response) ->
                ResponseEntity.status(response.getStatusCode()).body(
                        new String(response.getBody().readAllBytes(),
                                java.nio.charset.StandardCharsets.UTF_8)));
    }

    private JsonNode json(ResponseEntity<String> response) {
        try {
            return objectMapper.readTree(response.getBody());
        } catch (Exception error) {
            throw new IllegalStateException(error);
        }
    }

    private String login(String email) {
        ResponseEntity<String> response = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()));
        assertEquals(200, response.getStatusCode().value(), response.getBody());
        return json(response).get("accessToken").asText();
    }

    private String activeWorkshopId(String token) {
        ResponseEntity<String> me = call("GET", "/api/v1/auth/me", token, null);
        assertEquals(200, me.getStatusCode().value(), me.getBody());
        String id = json(me).path("activeWorkshopId").asText("");
        assertFalse(id.isBlank(), me.getBody());
        return id;
    }

    private String organisationId(String workshopId) {
        return jdbc.queryForObject("""
                SELECT HEX(organisation_id) FROM workshops
                WHERE HEX(id) = REPLACE(UPPER(?), '-', '')
                """, String.class, workshopId);
    }

    private Map<String, Object> orgLanguageConfig(String organisationId) {
        return jdbc.queryForMap("""
                SELECT enabled_languages, default_language FROM organisations
                WHERE HEX(id) = ?
                """, organisationId);
    }

    private void remember(String organisationId) {
        if (!touchedOrgIds.contains(organisationId)) {
            touchedOrgIds.add(organisationId);
        }
    }

    @AfterEach
    void restoreOrganisations() {
        for (String id : touchedOrgIds) {
            jdbc.update("""
                    UPDATE organisations SET enabled_languages = NULL, default_language = NULL
                    WHERE HEX(id) = ?
                    """, id);
        }
        touchedOrgIds.clear();
    }

    @Test
    void meStaysAdditiveAndCarriesTheOrganisationScope() {
        String platform = login(PLATFORM);
        ResponseEntity<String> platformMe = call("GET", "/api/v1/i18n/me", platform, null);
        assertEquals(200, platformMe.getStatusCode().value(), platformMe.getBody());
        JsonNode body = json(platformMe);
        // Old fields intact.
        assertTrue(body.hasNonNull("language"));
        assertTrue(body.hasNonNull("direction"));
        assertTrue(body.hasNonNull("fallback"));
        // Platform admin: no organisation -> every platform language.
        assertTrue(body.path("allowedLanguages").isArray());
        assertTrue(body.path("allowedLanguages").toString().contains("en"));
        assertEquals("en", body.path("defaultLanguage").asText());

        String adminA = login(ADMIN_A);
        String workshopA = activeWorkshopId(adminA);
        String orgA = organisationId(workshopA);
        remember(orgA);

        ResponseEntity<String> updated = call("PUT", "/api/v1/platform/workshops/" + workshopA,
                platform, Map.of("enabledLanguages", List.of("en", "ar"),
                        "defaultLanguage", "ar"));
        assertEquals(200, updated.getStatusCode().value(), updated.getBody());
        assertEquals("ar", json(updated).path("defaultLanguage").asText());

        ResponseEntity<String> scopedMe = call("GET", "/api/v1/i18n/me", adminA, null);
        assertEquals(200, scopedMe.getStatusCode().value(), scopedMe.getBody());
        JsonNode scoped = json(scopedMe);
        List<String> allowed = objectMapper.convertValue(scoped.path("allowedLanguages"),
                objectMapper.getTypeFactory().constructCollectionType(List.class, String.class));
        assertEquals(List.of("en", "ar"), allowed);
        assertEquals("ar", scoped.path("defaultLanguage").asText());
        // A pref outside the subset resolves to the org default, never blank.
        assertEquals("ar", scoped.path("language").asText());
        assertEquals("rtl", scoped.path("direction").asText());

        // Stored preference outside the subset is clamped on write too.
        ResponseEntity<String> set = call("PUT", "/api/v1/i18n/me", adminA,
                Map.of("language", "es"));
        assertEquals(200, set.getStatusCode().value(), set.getBody());
        assertEquals("ar", json(set).path("language").asText());
        String adminAId = users.findByEmailNormalized(ADMIN_A).orElseThrow()
                .getId().toString();
        assertEquals("ar", jdbc.queryForObject("""
                SELECT language_code FROM platform_user_language_preferences
                WHERE user_id = ?
                """, String.class, adminAId));
    }

    @Test
    void updateIsTenantScopedAndInvalidConfigChangesNothing() {
        String platform = login(PLATFORM);
        String workshopA = activeWorkshopId(login(ADMIN_A));
        String workshopB = activeWorkshopId(login(ADMIN_B));
        String orgA = organisationId(workshopA);
        String orgB = organisationId(workshopB);
        remember(orgA);
        remember(orgB);

        // Invalid code -> 422 and nothing persisted on either org.
        ResponseEntity<String> invalid = call("PUT", "/api/v1/platform/workshops/" + workshopA,
                platform, Map.of("enabledLanguages", List.of("en", "de")));
        assertEquals(422, invalid.getStatusCode().value(), invalid.getBody());
        assertNull(orgLanguageConfig(orgA).get("enabled_languages"));
        assertNull(orgLanguageConfig(orgB).get("enabled_languages"));

        // Valid subset on org A only.
        ResponseEntity<String> ok = call("PUT", "/api/v1/platform/workshops/" + workshopA,
                platform, Map.of("enabledLanguages", List.of("ar"), "defaultLanguage", "ar"));
        assertEquals(200, ok.getStatusCode().value(), ok.getBody());
        assertEquals("ar", orgLanguageConfig(orgA).get("enabled_languages"));
        assertEquals("ar", orgLanguageConfig(orgA).get("default_language"));
        // Tenant isolation: org B untouched by org A's update.
        assertNull(orgLanguageConfig(orgB).get("enabled_languages"));
        assertNull(orgLanguageConfig(orgB).get("default_language"));

        // Clearing the subset stores NULL (all enabled) again.
        ResponseEntity<String> cleared = call("PUT", "/api/v1/platform/workshops/" + workshopA,
                platform, Map.of("enabledLanguages", List.of()));
        assertEquals(200, cleared.getStatusCode().value(), cleared.getBody());
        assertNull(orgLanguageConfig(orgA).get("enabled_languages"));

        // Workshop admin cannot write platform org config.
        ResponseEntity<String> forbidden = call("PUT", "/api/v1/platform/workshops/" + workshopA,
                login(ADMIN_A), Map.of("enabledLanguages", List.of("en")));
        assertEquals(403, forbidden.getStatusCode().value(), forbidden.getBody());
        assertNotNull(orgLanguageConfig(orgA));
    }
}
