package com.truereport.localization;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M0-05 (spec §N item 5): workshop timezone persists end to end.
 * Create applies a validated IANA zone (default Asia/Dubai when omitted),
 * update persists changes and keeps the stored zone when omitted, invalid
 * zones are 400 with WORKSHOP_TIMEZONE_INVALID and nothing persists.
 * Authz unchanged: only PLATFORM_ADMIN writes; technicians never read a
 * workshop record (404), workshop admins cannot use the platform API (403).
 * Also pins the served zone catalog GET /api/v1/platform/timezones.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class WorkshopTimezoneIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> createdWorkshopIds = new ArrayList<>();

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private ResponseEntity<String> call(String method, String path, String token, Object body) {
        if ("GET".equals(method)) {
            var req = client().get().uri(path);
            if (token != null) req.header("Authorization", "Bearer " + token);
            return req.retrieve().onStatus(status -> true, (request, response) -> {
            }).toEntity(String.class);
        }
        var req = ("PUT".equals(method)
                ? client().put().uri(path)
                : client().post().uri(path)).contentType(MediaType.APPLICATION_JSON);
        if (token != null) req.header("Authorization", "Bearer " + token);
        if (body != null) req.body(body);
        return req.retrieve().onStatus(status -> true, (request, response) -> {
        }).toEntity(String.class);
    }

    private JsonNode json(ResponseEntity<String> resp) {
        try {
            return objectMapper.readTree(resp.getBody());
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String login(String email) {
        ResponseEntity<String> resp = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()));
        assertEquals(200, resp.getStatusCode().value(), resp.getBody());
        return json(resp).get("accessToken").asText();
    }

    private String storedTimezone(String workshopId) {
        return jdbc.queryForObject(
                "SELECT timezone FROM workshops WHERE HEX(id) = REPLACE(UPPER(?), '-', '')",
                String.class, workshopId);
    }

    private Map<String, Object> createBody(String name, String timezone) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("name", name);
        body.put("contactEmail", "tz-" + RUN + "-" + name.toLowerCase().replace(' ', '-') + "@truereport.test");
        if (timezone != null) body.put("timezone", timezone);
        return body;
    }

    @BeforeEach
    void clearCreated() {
        createdWorkshopIds.clear();
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String id : createdWorkshopIds) {
                    jdbc.update("DELETE FROM workshops WHERE HEX(id) = REPLACE(UPPER(?), '-', '')", id);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }

    @Test
    void createAppliesZoneDefaultsAndPersistsUpdates() {
        String platform = login("platform@truereport.test");

        // Create with Europe/Berlin -> applied + returned + stored.
        ResponseEntity<String> berlin = call("POST", "/api/v1/platform/workshops", platform,
                createBody("TZ Berlin " + RUN, "Europe/Berlin"));
        assertEquals(201, berlin.getStatusCode().value(), berlin.getBody());
        JsonNode berlinBody = json(berlin);
        assertEquals("Europe/Berlin", berlinBody.get("timezone").asText());
        String berlinId = berlinBody.get("id").asText();
        createdWorkshopIds.add(berlinId);
        assertEquals("Europe/Berlin", storedTimezone(berlinId));

        // Read back through the tenancy DTO (GET /workshops/{id}).
        ResponseEntity<String> readBack = call("GET", "/api/v1/workshops/" + berlinId, platform, null);
        assertEquals(200, readBack.getStatusCode().value(), readBack.getBody());
        assertEquals("Europe/Berlin", json(readBack).get("timezone").asText());

        // Create omitted -> entity default Asia/Dubai.
        ResponseEntity<String> defaulted = call("POST", "/api/v1/platform/workshops", platform,
                createBody("TZ Default " + RUN, null));
        assertEquals(201, defaulted.getStatusCode().value(), defaulted.getBody());
        JsonNode defaultedBody = json(defaulted);
        assertEquals("Asia/Dubai", defaultedBody.get("timezone").asText());
        String defaultedId = defaultedBody.get("id").asText();
        createdWorkshopIds.add(defaultedId);
        assertEquals("Asia/Dubai", storedTimezone(defaultedId));

        // Update to Asia/Riyadh -> persisted + returned.
        ResponseEntity<String> updated = call("PUT", "/api/v1/platform/workshops/" + berlinId, platform,
                Map.of("timezone", "Asia/Riyadh"));
        assertEquals(200, updated.getStatusCode().value(), updated.getBody());
        assertEquals("Asia/Riyadh", json(updated).get("timezone").asText());
        assertEquals("Asia/Riyadh", storedTimezone(berlinId));

        // Update omitted (name only) -> zone unchanged.
        ResponseEntity<String> renamed = call("PUT", "/api/v1/platform/workshops/" + berlinId, platform,
                Map.of("name", "TZ Berlin Renamed " + RUN));
        assertEquals(200, renamed.getStatusCode().value(), renamed.getBody());
        assertEquals("Asia/Riyadh", json(renamed).get("timezone").asText());
        assertEquals("Asia/Riyadh", storedTimezone(berlinId));
    }

    @Test
    void invalidZoneIs400AndNothingPersists() {
        String platform = login("platform@truereport.test");

        ResponseEntity<String> badCreate = call("POST", "/api/v1/platform/workshops", platform,
                createBody("TZ Bad " + RUN, "Mars/Olympus_Mons"));
        assertEquals(400, badCreate.getStatusCode().value(), badCreate.getBody());
        assertTrue(badCreate.getBody().contains("WORKSHOP_TIMEZONE_INVALID"), badCreate.getBody());
        Integer leaked = jdbc.queryForObject(
                "SELECT COUNT(*) FROM workshops WHERE name = ?", Integer.class, "TZ Bad " + RUN);
        assertEquals(0, leaked);

        String id = json(call("POST", "/api/v1/platform/workshops", platform,
                createBody("TZ Guard " + RUN, "Europe/Berlin"))).get("id").asText();
        createdWorkshopIds.add(id);

        // Invalid update (with a name change riding along) -> 400, no partial persist.
        ResponseEntity<String> badUpdate = call("PUT", "/api/v1/platform/workshops/" + id, platform,
                Map.of("name", "TZ Guard Should Not Stick", "timezone", "Not/AZone"));
        assertEquals(400, badUpdate.getStatusCode().value(), badUpdate.getBody());
        assertTrue(badUpdate.getBody().contains("WORKSHOP_TIMEZONE_INVALID"), badUpdate.getBody());
        String storedName = jdbc.queryForObject(
                "SELECT name FROM workshops WHERE HEX(id) = REPLACE(UPPER(?), '-', '')",
                String.class, id);
        assertEquals("TZ Guard " + RUN, storedName);
        assertEquals("Europe/Berlin", storedTimezone(id));
    }

    @Test
    void timezoneCatalogIsPlatformOnlyAndSorted() {
        String platform = login("platform@truereport.test");

        ResponseEntity<String> catalog = call("GET", "/api/v1/platform/timezones", platform, null);
        assertEquals(200, catalog.getStatusCode().value(), catalog.getBody());
        List<String> zones = new ArrayList<>();
        json(catalog).forEach(node -> zones.add(node.asText()));
        assertTrue(zones.contains("Asia/Dubai"), "catalog must contain the default zone");
        assertTrue(zones.contains("Europe/Berlin"));
        List<String> sorted = new ArrayList<>(zones);
        sorted.sort(null);
        assertEquals(sorted, zones);

        String workshopAdmin = login("admin.a@truereport.test");
        assertEquals(403, call("GET", "/api/v1/platform/timezones", workshopAdmin, null)
                .getStatusCode().value());
        assertEquals(403, call("POST", "/api/v1/platform/workshops", workshopAdmin,
                createBody("TZ Forbidden " + RUN, "Europe/Berlin")).getStatusCode().value());

        String technician = login("tech.a@truereport.test");
        // Technicians never read workshop records (neutral 404, WorkshopService).
        assertEquals(404, call("GET",
                "/api/v1/workshops/00000000-0000-0000-0000-000000000000",
                technician, null).getStatusCode().value());
    }
}
