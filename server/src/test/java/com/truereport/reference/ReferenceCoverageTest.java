package com.truereport.reference;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (reference data): read paths (ETag/304, draft visibility,
 * unknown taxonomy 404), backend-defined write refusals, update
 * validation branches, reorder, impact, and transition guards.
 * Mutations run against seeded rows and are restored in finally blocks.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ReferenceCoverageTest {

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

    private JsonNode findByCode(JsonNode list, String code) {
        for (JsonNode row : list) {
            if (code.equals(row.path("code").asText())) {
                return row;
            }
        }
        return null;
    }

    private static Map<String, Object> mutated(Map<String, Object> base, String key, Object value) {
        Map<String, Object> copy = new HashMap<>(base);
        copy.put(key, value);
        return copy;
    }

    private Map<String, Object> writeBodyFrom(JsonNode row) {
        Map<String, Object> body = new HashMap<>();
        body.put("labelKey", row.path("labelKey").asText());
        body.put("tone", row.path("tone").asText("neutral"));
        body.put("icon", row.path("icon").asText("circle"));
        body.put("order", row.path("order").asInt(0));
        body.put("selectable", row.path("selectable").asBoolean(true));
        List<Object> visibleFor = new ArrayList<>();
        row.path("visibleFor").forEach(v -> visibleFor.add(v.asText()));
        body.put("visibleFor", visibleFor.isEmpty() ? List.of("platform_admin") : visibleFor);
        List<Object> allowedNext = new ArrayList<>();
        row.path("allowedNext").forEach(v -> allowedNext.add(v.asText()));
        body.put("allowedNext", allowedNext);
        return body;
    }

    @Test
    void readsSupportEtagDraftVisibilityAndUnknownTaxonomy() {
        String plat = tokenOf("platform@truereport.test");
        String tech = tokenOf("tech.a@truereport.test");

        ResponseEntity<String> first = raw("GET", "/api/v1/reference/statuses/job", plat, null);
        assertEquals(200, first.getStatusCode().value());
        String etag = first.getHeaders().getETag();
        assertTrue(etag != null && !etag.isBlank(), "ETag header expected");
        JsonNode jobs = read(first.getBody());
        assertTrue(jobs.isArray() && jobs.size() > 0, jobs.toString());
        assertTrue(findByCode(jobs, "IN_PROGRESS") != null, jobs.toString());

        ResponseEntity<String> cached = client().get().uri("/api/v1/reference/statuses/job")
                .header("Authorization", "Bearer " + plat)
                .header("If-None-Match", etag)
                .retrieve().toEntity(String.class);
        assertEquals(304, cached.getStatusCode().value());

        JsonNode enums = json("GET", "/api/v1/reference/enums/severity", plat, null);
        assertTrue(enums.isArray() && enums.size() > 0, enums.toString());

        JsonNode transitions = json("GET", "/api/v1/reference/transitions/job", plat, null);
        assertTrue(transitions.isArray(), transitions.toString());

        JsonNode dropdowns = json("GET", "/api/v1/reference/dropdowns/ISSUE_TYPE", plat, null);
        assertTrue(dropdowns.isArray(), dropdowns.toString());

        // Drafts are platform-only.
        expectFail("FORBIDDEN", 403,
                () -> raw("GET", "/api/v1/reference/statuses/job?includeDraft=true", tech, null));
        assertEquals(200, raw("GET", "/api/v1/reference/statuses/job?includeDraft=true", plat, null)
                .getStatusCode().value());

        // Unknown taxonomy segments → 404 on every read surface.
        expectFail("NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/reference/statuses/nope", plat, null));
        expectFail("NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/reference/enums/nope", plat, null));
        expectFail("NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/reference/transitions/nope", plat, null));
        expectFail("NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/reference/dropdowns/NOPE", plat, null));

        // Anonymous read → 401.
        expectFail("UNAUTHENTICATED", 401,
                () -> raw("GET", "/api/v1/reference/statuses/job", null, null));
    }

    @Test
    void backendDefinedCodesRefuseCreateAndRetire() {
        String plat = tokenOf("platform@truereport.test");
        Map<String, Object> body = Map.of(
                "labelKey", "common.cancel", "tone", "danger", "icon", "circle",
                "order", 99, "selectable", true, "visibleFor", List.of("platform_admin"));

        expectFail("REFERENCE_CODES_BACKEND_DEFINED", 422,
                () -> raw("POST", "/api/v1/reference/statuses/job", plat, body));
        expectFail("REFERENCE_CODES_BACKEND_DEFINED", 422,
                () -> raw("POST", "/api/v1/reference/statuses/job/IN_PROGRESS/retire", plat, null));
        expectFail("REFERENCE_CODES_BACKEND_DEFINED", 422,
                () -> raw("POST", "/api/v1/reference/enums/severity", plat, body));
        expectFail("REFERENCE_CODES_BACKEND_DEFINED", 422,
                () -> raw("POST", "/api/v1/reference/enums/severity/MINOR/retire", plat, null));

        // Unknown taxonomy on writes → 404 before the backend-defined refusal.
        expectFail("NOT_FOUND", 404,
                () -> raw("POST", "/api/v1/reference/statuses/nope", plat, body));
    }

    @Test
    void updateValidatesAndRestoresSeededRow() {
        String plat = tokenOf("platform@truereport.test");
        String ws = tokenOf("admin.a@truereport.test");

        JsonNode jobs = json("GET", "/api/v1/reference/statuses/job", plat, null);
        JsonNode row = findByCode(jobs, "IN_PROGRESS");
        assertTrue(row != null, jobs.toString());
        Map<String, Object> original = writeBodyFrom(row);
        String path = "/api/v1/reference/statuses/job/IN_PROGRESS";

        try {
            // Happy path: change tone + order, verify, (restore in finally).
            Map<String, Object> changed = new HashMap<>(original);
            changed.put("tone", "warning".equals(original.get("tone")) ? "info" : "warning");
            changed.put("order", ((Number) original.get("order")).intValue() + 7);
            JsonNode updated = json("PUT", path, plat, changed);
            assertEquals(changed.get("tone"), updated.path("tone").asText());
            assertEquals(((Number) changed.get("order")).intValue(), updated.path("order").asInt());

            expectFail("LABEL_KEY_UNKNOWN", 422,
                    () -> raw("PUT", path, plat, mutated(original, "labelKey", "no.such.catalog.key")));
            expectFail("TONE_INVALID", 422,
                    () -> raw("PUT", path, plat, mutated(original, "tone", "sparkly")));
            expectFail("ORDER_INVALID", 422,
                    () -> raw("PUT", path, plat, mutated(original, "order", -1)));
            expectFail("VISIBLE_FOR_INVALID", 422,
                    () -> raw("PUT", path, plat, mutated(original, "visibleFor", List.of("martians"))));
            expectFail("VISIBLE_FOR_INVALID", 422,
                    () -> raw("PUT", path, plat, mutated(original, "visibleFor", List.of())));
            expectFail("CODE_IMMUTABLE", 422,
                    () -> raw("PUT", path, plat, mutated(original, "code", "RENAMED")));

            // Unknown code → 404; workshop caller → 403.
            expectFail("NOT_FOUND", 404,
                    () -> raw("PUT", "/api/v1/reference/statuses/job/NOPE_CODE", plat, original));
            expectFail("FORBIDDEN", 403, () -> raw("PUT", path, ws, original));

            // Publish on a non-DRAFT row → 409 REFERENCE_STATE_INVALID.
            expectFail("REFERENCE_STATE_INVALID", 409,
                    () -> raw("POST", path + "/publish", plat, null));
        } finally {
            json("PUT", path, plat, original);
        }

        JsonNode restored = findByCode(json("GET", "/api/v1/reference/statuses/job", plat, null), "IN_PROGRESS");
        assertEquals(original.get("tone"), restored.path("tone").asText());
        assertEquals(((Number) original.get("order")).intValue(), restored.path("order").asInt());
    }

    @Test
    void reorderValidatesAndRestores() {
        String plat = tokenOf("platform@truereport.test");
        JsonNode jobs = json("GET", "/api/v1/reference/statuses/job", plat, null);
        JsonNode first = jobs.get(0);
        JsonNode second = jobs.get(1);
        assertTrue(first != null && second != null, jobs.toString());

        expectFail("REORDER_INVALID", 422, () -> raw("PUT", "/api/v1/reference/statuses/job/reorder",
                plat, List.of(Map.of("code", "  ", "order", 1))));
        expectFail("REORDER_INVALID", 422, () -> raw("PUT", "/api/v1/reference/statuses/job/reorder",
                plat, List.of(Map.of("code", first.path("code").asText(), "order", -2))));
        expectFail("NOT_FOUND", 404, () -> raw("PUT", "/api/v1/reference/statuses/job/reorder",
                plat, List.of(Map.of("code", "NOPE_CODE", "order", 1))));

        try {
            JsonNode reordered = json("PUT", "/api/v1/reference/statuses/job/reorder", plat, List.of(
                    Map.of("code", first.path("code").asText(), "order", 900),
                    Map.of("code", second.path("code").asText(), "order", 901)));
            JsonNode a = findByCode(reordered, first.path("code").asText());
            assertEquals(900, a.path("order").asInt());
        } finally {
            json("PUT", "/api/v1/reference/statuses/job/reorder", plat, List.of(
                    Map.of("code", first.path("code").asText(), "order", first.path("order").asInt()),
                    Map.of("code", second.path("code").asText(), "order", second.path("order").asInt())));
        }
    }

    @Test
    void impactAndTransitionGuards() {
        String plat = tokenOf("platform@truereport.test");

        JsonNode impact = json("GET", "/api/v1/reference/job/IN_PROGRESS/impact", plat, null);
        assertTrue(impact.hasNonNull("domain") || impact.hasNonNull("code")
                || impact.isObject(), impact.toString());
        expectFail("NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/reference/job/NOPE_CODE/impact", plat, null));
        expectFail("NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/reference/nope/IN_PROGRESS/impact", plat, null));

        // Workflow graphs are backend-defined: replace always conflicts for known entities.
        expectFail("WORKFLOW_BACKEND_DEFINED", 409, () -> raw("PUT",
                "/api/v1/reference/transitions/job", plat,
                List.of(Map.of("fromCode", "A", "toCode", "B", "role", "PLATFORM_ADMIN"))));
        expectFail("NOT_FOUND", 404, () -> raw("PUT",
                "/api/v1/reference/transitions/nope", plat, List.of()));
    }
}
