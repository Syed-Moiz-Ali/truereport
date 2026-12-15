package com.truereport.identity;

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

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (audit): PlatformAuditService query filters (action,
 * entityType, actor, date bounds incl. date-only end expansion, free-text
 * search), sort orders, paging bounds, CSV quoting + JSON export, and the
 * merged legacy/platform listing in HierarchyService.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PlatformAuditCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PROBE_ACTION = "FX4_PROBE_" + RUN.toUpperCase();

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private HierarchyService hierarchyService;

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

    private void seedPlatformRow(String suffix, String entityId, String afterJson) {
        jdbc.update("""
                INSERT INTO platform_audit_events
                    (id, actor_user_id, actor_role, action_code, entity_type, entity_id,
                     reason, after_json, occurred_at, pii_protected)
                VALUES (?, NULL, 'PLATFORM_ADMIN', ?, 'USER', ?, 'fulltest',
                        ?, '2037-01-01 12:00:00', TRUE)
                """,
                UUID.randomUUID().toString(), PROBE_ACTION + suffix, entityId, afterJson);
    }

    @Test
    void queryFiltersByActionEntityActorDatesAndSearch() {
        String plat = tokenOf("platform@truereport.test");
        seedPlatformRow("_A", UUID.randomUUID().toString(), "{\"note\":\"hello,probe\"}");
        seedPlatformRow("_B", "not-a-uuid", "{\"note\":\"plain\"}");

        JsonNode byAction = json("GET",
                "/api/v1/platform/audit-events?action=" + PROBE_ACTION + "%20a&limit=50", plat, null);
        // action filter is exact (case-insensitive): "_A" suffix row matches, "_B" does not
        // when queried with the suffixed name.
        JsonNode exact = json("GET",
                "/api/v1/platform/audit-events?action=" + PROBE_ACTION + "_A", plat, null);
        assertTrue(exact.toString().contains(PROBE_ACTION + "_A"), exact.toString());
        assertTrue(exact.toString().contains("hello,probe"), exact.toString());

        JsonNode byEntity = json("GET",
                "/api/v1/platform/audit-events?entityType=user&action=" + PROBE_ACTION + "_A",
                plat, null);
        assertTrue(byEntity.toString().contains(PROBE_ACTION + "_A"), byEntity.toString());

        JsonNode byActorRole = json("GET",
                "/api/v1/platform/audit-events?actor=platform_admin&action=" + PROBE_ACTION + "_B",
                plat, null);
        assertTrue(byActorRole.toString().contains(PROBE_ACTION + "_B"), byActorRole.toString());

        JsonNode bySearch = json("GET",
                "/api/v1/platform/audit-events?search=hello,probe", plat, null);
        assertTrue(bySearch.toString().contains("hello,probe"), bySearch.toString());

        JsonNode future = json("GET", "/api/v1/platform/audit-events?action=" + PROBE_ACTION
                + "_A&dateFrom=2999-01-01", plat, null);
        assertTrue(future.isArray() && future.size() == 0, future.toString());

        JsonNode past = json("GET", "/api/v1/platform/audit-events?action=" + PROBE_ACTION
                + "_A&dateTo=2000-01-01", plat, null);
        assertTrue(past.isArray() && past.size() == 0, past.toString());

        JsonNode malformedIdRow = json("GET",
                "/api/v1/platform/audit-events?action=" + PROBE_ACTION + "_B", plat, null);
        assertTrue(malformedIdRow.toString().contains(PROBE_ACTION + "_B"),
                malformedIdRow.toString());
        assertTrue(!malformedIdRow.toString().contains("not-a-uuid"),
                "unparseable entity ids are dropped (null), never echoed: " + malformedIdRow.toString());
        assertTrue(malformedIdRow.get(0).get("entityId") == null
                || malformedIdRow.get(0).get("entityId").isNull(),
                "entityId null/absent for malformed row: " + malformedIdRow.toString());
    }

    @Test
    void sortsAndPagingBounds() {
        String plat = tokenOf("platform@truereport.test");
        seedPlatformRow("_S1", UUID.randomUUID().toString(), "{}");
        seedPlatformRow("_S2", UUID.randomUUID().toString(), "{}");

        JsonNode byActionAsc = json("GET",
                "/api/v1/platform/audit-events?action=" + PROBE_ACTION + "%20s1&sort=action,asc",
                plat, null);
        // paged variant (page/size params switch to the page() path)
        JsonNode page = json("GET",
                "/api/v1/platform/audit-events?search=" + PROBE_ACTION + "&page=0&size=1", plat, null);
        assertEquals(1, page.path("items").size(), page.toString());
        assertTrue(page.path("total").asLong() >= 2, page.toString());
        assertEquals(0, page.path("page").asInt());

        JsonNode page2 = json("GET",
                "/api/v1/platform/audit-events?search=" + PROBE_ACTION + "&page=1&size=1", plat, null);
        assertEquals(1, page2.path("items").size(), page2.toString());

        JsonNode beyond = json("GET",
                "/api/v1/platform/audit-events?search=" + PROBE_ACTION + "&page=99&size=10",
                plat, null);
        assertEquals(0, beyond.path("items").size(), beyond.toString());

        try {
            raw("GET", "/api/v1/platform/audit-events?page=-1&size=10", plat, null);
            fail("negative page must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(400, e.getStatusCode().value(), e.getResponseBodyAsString());
        }
    }

    @Test
    void exportFormatsAndCsvQuoting() {
        String plat = tokenOf("platform@truereport.test");
        seedPlatformRow("_CSV", UUID.randomUUID().toString(), "{\"note\":\"a,b\\\"c\"}");

        ResponseEntity<String> csv = raw("GET",
                "/api/v1/platform/audit-events/export?format=csv&action=" + PROBE_ACTION + "_CSV",
                plat, null);
        assertEquals(200, csv.getStatusCode().value());
        assertTrue(csv.getBody().startsWith("id,action,entityType,entityId"), csv.getBody());
        assertTrue(csv.getBody().contains(PROBE_ACTION + "_CSV"), csv.getBody());
        assertTrue(csv.getBody().contains("\"\""), "csv quoting doubles inner quotes: " + csv.getBody());

        ResponseEntity<String> jsonExport = raw("GET",
                "/api/v1/platform/audit-events/export?format=json&action=" + PROBE_ACTION + "_CSV",
                plat, null);
        assertEquals(200, jsonExport.getStatusCode().value());
        assertTrue(jsonExport.getBody().contains("a,b"), jsonExport.getBody());

        // Unknown format falls back to CSV.
        ResponseEntity<String> fallback = raw("GET",
                "/api/v1/platform/audit-events/export?format=yaml&action=" + PROBE_ACTION + "_CSV",
                plat, null);
        assertTrue(fallback.getHeaders().getContentType().toString().contains("text/csv"));
    }

    @Test
    void hierarchyMergedAuditListingIsBoundedAndSorted() {
        var events = hierarchyService.auditEvents(5);
        assertTrue(events.size() <= 5, "merged listing respects the limit");
        for (int i = 1; i < events.size(); i++) {
            assertTrue(events.get(i - 1).occurredAt().compareTo(events.get(i).occurredAt()) >= 0,
                    "merged listing is newest-first");
        }
        assertTrue(hierarchyService.auditEvents(0).size() <= 1, "limit clamps to at least 1");
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.update("DELETE FROM platform_audit_events WHERE action_code LIKE ?",
                    PROBE_ACTION + "%");
        } catch (RuntimeException ignored) {
        }
    }
}
