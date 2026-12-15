package com.truereport.governance;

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
 * FULLTEST F2 (governance): config-health aggregation + filtering, impact
 * analysis per entity type, and the release lifecycle state machine
 * (DRAFT → REVIEW → APPROVED → PUBLISHED → DEPRECATED) with maker-checker.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class GovernanceCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> releaseIds = new ArrayList<>();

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

    private JsonNode login(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()));
    }

    private String tokenOf(String email) {
        return login(email).get("accessToken").asText();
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

    @Test
    void configHealthAggregatesAndFiltersChecks() {
        String plat = tokenOf("platform@truereport.test");

        JsonNode all = json("GET", "/api/v1/platform/config-health", plat, null);
        assertTrue(all.path("checks").isArray(), all.toString());
        assertEquals(6, all.path("checks").size(), all.toString());
        assertTrue(all.path("checks").toString().contains("TRANSLATION"), all.toString());

        JsonNode filtered = json("GET", "/api/v1/platform/config-health/TRANSLATION", plat, null);
        assertTrue(filtered.path("checks").size() >= 1, filtered.toString());
        assertTrue(filtered.path("checks").toString().contains("TRANSLATION"), filtered.toString());

        JsonNode none = json("GET", "/api/v1/platform/config-health/NOPE", plat, null);
        assertEquals(0, none.path("checks").size(), none.toString());
        assertEquals(true, none.path("healthy").asBoolean());

        String wsA = tokenOf("admin.a@truereport.test");
        expectFail("FORBIDDEN", 403,
                () -> raw("GET", "/api/v1/platform/config-health", wsA, null));
    }

    @Test
    void impactCoversCategoryItemTemplateAndRejectsOthers() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = jdbc.queryForObject(
                "SELECT CAST(id AS CHAR) FROM platform_categories LIMIT 1", String.class);
        String itemVersionId = jdbc.queryForObject(
                "SELECT CAST(i.id AS CHAR) FROM platform_items i "
                        + "JOIN platform_categories c ON c.id = i.category_id "
                        + "ORDER BY i.created_at ASC LIMIT 1", String.class);
        String templateId = jdbc.queryForObject(
                "SELECT id FROM platform_templates LIMIT 1", String.class);

        JsonNode cat = json("GET", "/api/v1/platform/master/CATEGORY/" + categoryId + "/impact",
                plat, null);
        assertEquals("CATEGORY", cat.path("entityType").asText());
        JsonNode item = json("GET", "/api/v1/platform/master/ITEM/" + itemVersionId + "/impact",
                plat, null);
        assertEquals("ITEM", item.path("entityType").asText());
        JsonNode template = json("GET",
                "/api/v1/platform/master/TEMPLATE/" + templateId + "/impact", plat, null);
        assertEquals("TEMPLATE", template.path("entityType").asText());

        expectFail("IMPACT_ENTITY_UNSUPPORTED", 422, () -> raw("GET",
                "/api/v1/platform/master/WIDGET/" + categoryId + "/impact", plat, null));
    }

    @Test
    void releaseLifecycleWithMakerChecker() {
        JsonNode loginA = login("platform@truereport.test");
        String platA = loginA.get("accessToken").asText();
        String userA = loginA.get("user").get("id").asText();
        JsonNode loginB = login("platform.b@truereport.test");
        String platB = loginB.get("accessToken").asText();
        String userB = loginB.get("user").get("id").asText();

        String categoryId = jdbc.queryForObject(
                "SELECT CAST(id AS CHAR) FROM platform_categories LIMIT 1", String.class);

        expectFail("RELEASE_INVALID", 422, () -> raw("POST", "/api/v1/platform/releases", platA,
                Map.of("entityType", "CATEGORY")));

        JsonNode created = json("POST", "/api/v1/platform/releases", platA, Map.of(
                "entityType", "CATEGORY",
                "entityId", categoryId,
                "notes", "fulltest release " + RUN));
        String releaseId = created.path("id").asText();
        releaseIds.add(releaseId);
        assertEquals("DRAFT", created.path("status").asText());
        assertEquals(userA, created.path("createdBy").asText());

        // Skipping states is invalid.
        expectFail("RELEASE_TRANSITION_INVALID", 409, () -> raw("POST",
                "/api/v1/platform/releases/" + releaseId + "/publish", platA, null));
        expectFail("RELEASE_TRANSITION_INVALID", 409, () -> raw("POST",
                "/api/v1/platform/releases/" + releaseId + "/approve", platB,
                Map.of("reason", "skip")));

        JsonNode review = json("POST", "/api/v1/platform/releases/" + releaseId + "/submit",
                platA, null);
        assertEquals("REVIEW", review.path("status").asText());

        expectFail("MAKER_CHECKER_SELF_APPROVAL", 409, () -> raw("POST",
                "/api/v1/platform/releases/" + releaseId + "/approve", platA,
                Map.of("reason", "mine")));

        JsonNode approved = json("POST", "/api/v1/platform/releases/" + releaseId + "/approve",
                platB, Map.of("reason", "checked"));
        assertEquals("APPROVED", approved.path("status").asText());
        assertEquals(userB, approved.path("approvedBy").asText());

        JsonNode published = json("POST", "/api/v1/platform/releases/" + releaseId + "/publish",
                platA, null);
        assertEquals("PUBLISHED", published.path("status").asText());

        JsonNode deprecated = json("POST",
                "/api/v1/platform/releases/" + releaseId + "/deprecate", platA,
                Map.of("reason", "superseded"));
        assertEquals("DEPRECATED", deprecated.path("status").asText());

        expectFail("RELEASE_TRANSITION_INVALID", 409, () -> raw("POST",
                "/api/v1/platform/releases/" + releaseId + "/submit", platA, null));
        expectFail("NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/platform/releases/" + UUID.randomUUID() + "/submit", platA, null));

        JsonNode list = json("GET", "/api/v1/platform/releases", platA, null);
        assertTrue(list.toString().contains(releaseId), "release listed after lifecycle");
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String id : releaseIds) {
                    jdbc.update("DELETE FROM platform_releases WHERE id = ?", id);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
