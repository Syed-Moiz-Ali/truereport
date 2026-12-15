package com.truereport.identity;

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
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FIX.1 / A-FF-05 + D-FF-01: workshop deactivation requires a reason,
 * writes an audit event, blocks new sign-ins with 403 WORKSHOP_DISABLED,
 * and existing access tokens stop working (401) via CurrentUserService's
 * workshop-state check.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class WorkshopDisabledAccessTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ADMIN_E = "fix2.wsadmin." + RUN + "@truereport.test";
    private static final String PW = "Fix2Ws#12345";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private String workshopId;
    private String adminToken;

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

    private ResponseEntity<String> postRaw(String path, String token, Object body, String idem) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) req.header("Authorization", "Bearer " + token);
        if (idem != null) req.header("Idempotency-Key", idem);
        return req.body(body).retrieve().toEntity(String.class);
    }

    private JsonNode post(String path, String token, Object body, String idem) {
        ResponseEntity<String> resp = postRaw(path, token, body, idem);
        String out = resp.getBody();
        return out == null || out.isBlank() ? null : read(out);
    }

    private ResponseEntity<String> getRaw(String path, String token, boolean expectError) {
        var req = client().get().uri(path);
        if (token != null) req.header("Authorization", "Bearer " + token);
        return req.retrieve().toEntity(String.class);
    }

    private JsonNode get(String path, String token) {
        ResponseEntity<String> resp = getRaw(path, token, false);
        return read(resp.getBody());
    }

    private String login(String email, String password) {
        return post("/api/v1/auth/login", null, Map.of("email", email, "password", password), null)
                .get("accessToken").asText();
    }

    private String workshopStatus() {
        return jdbc.queryForObject(
                "SELECT status FROM workshops WHERE HEX(id) = REPLACE(UPPER(?), '-', '')",
                String.class, workshopId);
    }

    @Test
    void deactivateRequiresReasonAndBlocksSignInAndExistingTokens() {
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());
        JsonNode ws = post("/api/v1/platform/workshops", platTok, Map.of(
                "name", "FIX2 Workshop " + RUN,
                "location", "FIX2 City",
                "branchName", "FIX2 Branch",
                "contactEmail", "fix2.ws." + RUN + "@truereport.test",
                "timezone", "Asia/Karachi"), null);
        workshopId = ws.get("id").asText();
        assertNotNull(workshopId);

        post("/api/v1/platform/users", platTok, Map.of(
                "email", ADMIN_E, "displayName", "FIX2 Ws Admin",
                "temporaryPassword", PW, "role", "WORKSHOP_ADMIN",
                "workshopId", workshopId), "fix2-ws-adm-" + RUN);
        adminToken = login(ADMIN_E, PW);
        assertEquals(200, get("/api/v1/workshop/jobs", adminToken) != null ? 200 : 0);

        // Empty reason -> 400, workshop unchanged.
        try {
            postRaw("/api/v1/platform/workshops/" + workshopId + "/deactivate", platTok, Map.of(), null);
            org.junit.jupiter.api.Assertions.fail("deactivate with empty body must be rejected");
        } catch (org.springframework.web.client.HttpClientErrorException e) {
            assertEquals(400, e.getStatusCode().value());
            assertTrue(e.getResponseBodyAsString().contains("REASON_REQUIRED"),
                    "expected REASON_REQUIRED, got: " + e.getResponseBodyAsString());
        }
        assertEquals("ACTIVE", workshopStatus());

        // With reason -> disabled + audit event.
        JsonNode disabled = post("/api/v1/platform/workshops/" + workshopId + "/deactivate", platTok,
                Map.of("reason", "FIX.1 test deactivation"), null);
        assertEquals("DISABLED", disabled.get("status").asText());
        assertEquals("DISABLED", workshopStatus());
        Integer auditRows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE action_code = 'WORKSHOP_DEACTIVATED' AND entity_id = ?",
                Integer.class, workshopId);
        assertTrue(auditRows != null && auditRows >= 1, "WORKSHOP_DEACTIVATED audit event must exist");

        // Existing access token stops working (401 from CurrentUserService).
        try {
            get("/api/v1/workshop/jobs", adminToken);
            org.junit.jupiter.api.Assertions.fail("existing token must stop working after deactivation");
        } catch (org.springframework.web.client.HttpClientErrorException e) {
            assertEquals(401, e.getStatusCode().value());
        }

        // Fresh sign-in -> 403 WORKSHOP_DISABLED.
        try {
            postRaw("/api/v1/auth/login", null, Map.of("email", ADMIN_E, "password", PW), null);
            org.junit.jupiter.api.Assertions.fail("disabled-workshop admin must not sign in");
        } catch (org.springframework.web.client.HttpClientErrorException e) {
            assertEquals(403, e.getStatusCode().value());
            assertTrue(e.getResponseBodyAsString().contains("WORKSHOP_DISABLED"),
                    "expected WORKSHOP_DISABLED, got: " + e.getResponseBodyAsString());
        }

        // Reactivate restores sign-in.
        post("/api/v1/platform/workshops/" + workshopId + "/reactivate", platTok,
                Map.of("reason", "FIX.1 test restore"), null);
        assertEquals("ACTIVE", workshopStatus());
        String restored = login(ADMIN_E, PW);
        assertNotNull(restored);
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                jdbc.update("DELETE FROM workshop_memberships WHERE user_id IN "
                        + "(SELECT id FROM users WHERE email_normalized = ?)", ADMIN_E);
                jdbc.update("DELETE FROM refresh_tokens WHERE user_id IN "
                        + "(SELECT id FROM users WHERE email_normalized = ?)", ADMIN_E);
                jdbc.update("DELETE FROM users WHERE email_normalized = ?", ADMIN_E);
                if (workshopId != null) {
                    jdbc.update("DELETE FROM workshops WHERE HEX(id) = REPLACE(UPPER(?), '-', '')", workshopId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
