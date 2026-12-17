package com.truereport.push;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.UserRepository;
import com.truereport.shared.security.SecretCipher;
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
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * M5-07 end to end (M5-enterprise §F/§G.7/§J): the spec-exact
 * {@code /technician/devices} lifecycle over HTTP - technician-only authz,
 * idempotent upsert by token, soft deactivation on delete, neutral 404 for
 * another user's row, and the device-handover rule (the same token under a
 * previous account is deactivated). The token itself never comes back.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.push.provider=logging",
        "truereport.delivery.worker-enabled=false",
        "truereport.webhook.worker-enabled=false",
})
class DeviceTokenApiIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private UserRepository users;
    @Autowired
    private DeviceTokenRepository deviceTokens;
    @Autowired
    private SecretCipher cipher;

    @LocalServerPort
    private int port;

    private UUID technicianId;
    private UUID adminId;
    private String technicianToken;
    private String adminToken;

    @BeforeEach
    void setUp() {
        technicianId = users.findByEmailNormalized("tech.a@truereport.test").orElseThrow().getId();
        adminId = users.findByEmailNormalized("admin.a@truereport.test").orElseThrow().getId();
        technicianToken = tokenOf("tech.a@truereport.test");
        adminToken = tokenOf("admin.a@truereport.test");
    }

    @AfterEach
    void cleanup() {
        jdbc.update("DELETE FROM device_tokens WHERE user_id IN"
                        + " (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')))",
                technicianId.toString(), adminId.toString());
    }

    // ------------------------------------------------------------------ http

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private JsonNode read(String body) {
        try {
            return body == null || body.isBlank() ? null : objectMapper.readTree(body);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private ResponseEntity<String> raw(String method, String path, String token, Object body) {
        RestClient.RequestHeadersSpec<?> req = switch (method) {
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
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

    private JsonNode register(String token, String platform, String raw) {
        return json("POST", "/api/v1/technician/devices", token,
                Map.of("token", raw, "platform", platform));
    }

    private int rowsFor(UUID userId) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM device_tokens WHERE user_id ="
                        + " UNHEX(REPLACE(?, '-', ''))", Integer.class, userId.toString());
        return count == null ? 0 : count;
    }

    private boolean active(UUID id) {
        Boolean active = jdbc.queryForObject("SELECT active FROM device_tokens"
                + " WHERE id = UNHEX(REPLACE(?, '-', ''))", Boolean.class, id.toString());
        return Boolean.TRUE.equals(active);
    }

    // ----------------------------------------------------------------- tests

    @Test
    void unauthenticatedIs401AndWorkshopAdminIs403() {
        expectFail(401, () -> raw("POST", "/api/v1/technician/devices", null,
                Map.of("token", "device-token-" + RUN, "platform", "ANDROID")));
        expectFail(403, () -> raw("POST", "/api/v1/technician/devices", adminToken,
                Map.of("token", "device-token-" + RUN, "platform", "ANDROID")));
    }

    @Test
    void registerUpsertsByTokenAndNeverReturnsTheToken() {
        String raw = "device-token-" + RUN;
        JsonNode first = register(technicianToken, "android", raw);

        assertEquals("ANDROID", first.get("platform").asText());
        assertEquals("TECHNICIAN", first.get("appClient").asText());
        assertTrue(first.get("active").asBoolean());
        assertNotNull(first.get("id"));
        assertNotNull(first.get("lastSeenAt"));
        assertFalse(first.toString().contains(raw), "the raw token never reaches a response");
        assertEquals(1, rowsFor(technicianId));

        String firstId = first.get("id").asText();
        JsonNode second = register(technicianToken, "ANDROID", raw);
        assertEquals(firstId, second.get("id").asText(), "same row, refreshed");
        assertEquals(1, rowsFor(technicianId), "no duplicate row for the same token");
    }

    @Test
    void invalidPlatformAndShortTokenAre422() {
        expectFail(422, () -> register(technicianToken, "BLACKBERRY", "device-token-" + RUN));
        expectFail(422, () -> register(technicianToken, "ANDROID", "short"));
    }

    @Test
    void deleteDeactivatesAndIsIdempotent() {
        String id = register(technicianToken, "IOS", "device-token-ios-" + RUN)
                .get("id").asText();

        ResponseEntity<String> deleted =
                raw("DELETE", "/api/v1/technician/devices/" + id, technicianToken, null);
        assertEquals(204, deleted.getStatusCode().value());
        assertFalse(active(UUID.fromString(id)));

        ResponseEntity<String> again =
                raw("DELETE", "/api/v1/technician/devices/" + id, technicianToken, null);
        assertEquals(204, again.getStatusCode().value(), "idempotent deactivation");
    }

    @Test
    void anotherUsersDeviceRowIsANeutral404() {
        DeviceToken adminRow = deviceTokens.save(new DeviceToken(adminId, null,
                DeviceToken.APP_CLIENT_TECHNICIAN, "WEB", cipher.encrypt("admin-token-" + RUN),
                DeviceTokenService.sha256("admin-token-" + RUN), LocalDateTime.now(ZoneOffset.UTC)));

        expectFail(404, () -> raw("DELETE", "/api/v1/technician/devices/" + adminRow.getId(),
                technicianToken, null));
        assertTrue(active(adminRow.getId()), "untouched");
    }

    @Test
    void registeringATokenDeactivatesItUnderThePreviousAccount() {
        String raw = "shared-device-" + RUN;
        DeviceToken adminRow = deviceTokens.save(new DeviceToken(adminId, null,
                DeviceToken.APP_CLIENT_TECHNICIAN, "ANDROID", cipher.encrypt(raw),
                DeviceTokenService.sha256(raw), LocalDateTime.now(ZoneOffset.UTC)));

        register(technicianToken, "ANDROID", raw);

        assertEquals(false, active(adminRow.getId()),
                "the device now belongs to the new account");
        assertEquals(1, rowsFor(technicianId));
    }

    private void expectFail(int status, Runnable action) {
        try {
            action.run();
            fail("expected " + status);
        } catch (HttpClientErrorException e) {
            assertEquals(status, e.getStatusCode().value(), e.getResponseBodyAsString());
        }
    }
}
