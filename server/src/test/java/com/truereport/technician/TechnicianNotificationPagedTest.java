package com.truereport.technician;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.jobs.PlatformJobStore;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * J11 Phase B: proves GET /api/v1/technician/notifications/paged pagination,
 * unread envelope count, unreadOnly filtering, flat /notifications compatibility,
 * and recipient isolation.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8",
        "DB_USER=truereport",
        "DB_PASSWORD=${DB_PASSWORD}",
        "JWT_SECRET=${JWT_SECRET}",
        "APP_ENCRYPTION_KEY=${APP_ENCRYPTION_KEY}",
        "APP_ENCRYPTION_KEY_PREVIOUS=${APP_ENCRYPTION_KEY_PREVIOUS:}",
        "APP_PII_KEYS=${APP_PII_KEYS:}",
        "APP_PII_ACTIVE_KEY_ID=${APP_PII_ACTIVE_KEY_ID:v1}",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TechnicianNotificationPagedTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ADMIN_E = "qa.j11b.admin." + RUN + "@truereport.test";
    private static final String TECH_E = "qa.j11b.tech." + RUN + "@truereport.test";
    private static final String OTHER_E = "qa.j11b.other." + RUN + "@truereport.test";
    private static final String PW = "J11BTest#1234";

    @Autowired
    private PlatformJobStore store;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private RestClient client;
    private final List<String> createdUserEmails = new ArrayList<>();
    private final List<String> createdNotificationIds = new ArrayList<>();

    private RestClient client() {
        if (client == null) {
            client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        }
        return client;
    }

    private JsonNode read(String body) {
        try {
            return objectMapper.readTree(body);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private JsonNode post(String path, String token, Object body, String idem) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        if (idem != null) {
            req.header("Idempotency-Key", idem);
        }
        String out = req.body(body).retrieve().body(String.class);
        return out == null || out.isBlank() ? null : read(out);
    }

    private JsonNode get(String path, String token) {
        var req = client().get().uri(path);
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        return read(req.retrieve().body(String.class));
    }

    private String login(String email, String password) {
        return post("/api/v1/auth/login", null,
                Map.of("email", email, "password", password), null).get("accessToken").asText();
    }

    @Test
    void notificationsPagedEnvelopeAndFlatBackwardsCompat() {
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());
        String workshopId = null;
        for (JsonNode w : get("/api/v1/platform/workshops", platTok)) {
            if ("Workshop B".equals(w.get("name").asText())) {
                workshopId = w.get("id").asText();
            }
        }
        assertNotNull(workshopId);

        post("/api/v1/platform/users", platTok, Map.of(
                "email", ADMIN_E,
                "displayName", "J11B Admin",
                "temporaryPassword", PW,
                "role", "WORKSHOP_ADMIN",
                "workshopId", workshopId), "j11b-adm-" + RUN);
        createdUserEmails.add(ADMIN_E);
        String admTok = login(ADMIN_E, PW);

        String techId = post("/api/v1/workshop/technicians", admTok, Map.of(
                "email", TECH_E,
                "displayName", "J11B Tech",
                "initialPassword", PW), "j11b-t1-" + RUN).get("userId").asText();
        createdUserEmails.add(TECH_E);
        String techTok = login(TECH_E, PW);

        String otherId = post("/api/v1/workshop/technicians", admTok, Map.of(
                "email", OTHER_E,
                "displayName", "J11B Other",
                "initialPassword", PW), "j11b-t2-" + RUN).get("userId").asText();
        createdUserEmails.add(OTHER_E);

        // Insert 30 notifications for tech (first 5 marked read -> 25 unread) + 1 for other tech.
        for (int i = 0; i < 30; i++) {
            String id = store.insertNotification(
                    workshopId,
                    techId,
                    "JOB_ASSIGNED",
                    "{\"title\":\"Job #" + i + "\"}");
            createdNotificationIds.add(id);
            if (i < 5) {
                store.markNotificationRead(id);
            }
        }
        createdNotificationIds.add(store.insertNotification(
                workshopId, otherId, "JOB_ASSIGNED", "{\"title\":\"Other tech\"}"));

        // Auth guard: unauthenticated & admin denied on technician endpoint.
        assertThrows(HttpClientErrorException.Unauthorized.class, () ->
                get("/api/v1/technician/notifications/paged", null));
        assertThrows(HttpClientErrorException.Forbidden.class, () ->
                get("/api/v1/technician/notifications/paged", admTok));

        // Page 0 (25 items)
        JsonNode p0 = get("/api/v1/technician/notifications/paged?page=0&size=25", techTok);
        assertEquals(25, p0.get("items").size());
        assertEquals(0, p0.get("page").asInt());
        assertEquals(25, p0.get("size").asInt());
        assertEquals(30L, p0.get("total").asLong());
        assertEquals(2, p0.get("totalPages").asInt());
        assertEquals(25L, p0.get("unread").asLong());

        // Page 1 (remaining 5 items, disjoint IDs)
        JsonNode p1 = get("/api/v1/technician/notifications/paged?page=1&size=25", techTok);
        assertEquals(5, p1.get("items").size());
        assertEquals(1, p1.get("page").asInt());
        assertEquals(30L, p1.get("total").asLong());
        assertEquals(25L, p1.get("unread").asLong());

        Set<String> seen = new HashSet<>();
        for (JsonNode n : p0.get("items")) {
            assertTrue(seen.add(n.get("id").asText()));
        }
        for (JsonNode n : p1.get("items")) {
            assertTrue(seen.add(n.get("id").asText()));
        }
        assertEquals(30, seen.size());

        // unreadOnly=true
        JsonNode unreadPage = get("/api/v1/technician/notifications/paged?unreadOnly=true&page=0&size=20", techTok);
        assertEquals(20, unreadPage.get("items").size());
        assertEquals(25L, unreadPage.get("total").asLong());
        assertEquals(2, unreadPage.get("totalPages").asInt());
        assertEquals(25L, unreadPage.get("unread").asLong());

        // Mark one unread item read -> unread drops to 24
        String firstUnreadId = unreadPage.get("items").get(0).get("id").asText();
        post("/api/v1/technician/notifications/" + firstUnreadId + "/read", techTok, Map.of(), null);
        JsonNode afterRead = get("/api/v1/technician/notifications/paged?page=0&size=25", techTok);
        assertEquals(24L, afterRead.get("unread").asLong());

        // Flat /notifications still returns array
        JsonNode flat = get("/api/v1/technician/notifications", techTok);
        assertTrue(flat.isArray());
        assertEquals(30, flat.size());
    }

    @AfterEach
    void cleanup() {
        try {
            for (String id : createdNotificationIds) {
                jdbc.update("DELETE FROM platform_notifications WHERE id = ?", id);
            }
            for (String email : createdUserEmails) {
                jdbc.update("DELETE FROM workshop_memberships WHERE user_id IN "
                        + "(SELECT id FROM users WHERE email_normalized = ?)", email);
                jdbc.update("DELETE FROM users WHERE email_normalized = ?", email);
            }
        } catch (Exception ignored) {
        }
    }
}
