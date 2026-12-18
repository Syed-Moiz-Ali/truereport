package com.truereport.shared.security;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;

/**
 * M0-04 (spec §L item 2) + M6-08: /actuator/prometheus is platform-only.
 * Unauthenticated -> 401, platform sub-roles -> OWNER 200 but BILLING and
 * SUPPORT_RO 403, workshop roles -> 403, legacy PLATFORM_ADMIN token -> 200
 * (M2-01 grace), /actuator/health stays public (the uptime target).
 * Statuses pinned to SecurityProblemWriter (401 UNAUTHENTICATED / 403
 * FORBIDDEN).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        // Mirror run-backend.ps1/compose: no SMTP server in tests, and the
        // mail health indicator would otherwise drag /actuator/health to 503.
        "management.health.mail.enabled=false",
})
class ActuatorPrometheusSecurityTest {

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private JwtService jwtService;

    @LocalServerPort
    private int port;

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private ResponseEntity<String> get(String path, String token) {
        var req = client().get().uri(path);
        if (token != null) req.header("Authorization", "Bearer " + token);
        return req.retrieve().onStatus(status -> true, (request, response) -> {
        }).toEntity(String.class);
    }

    private String login(String email) {
        ResponseEntity<String> resp = client().post().uri("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("email", email, "password", TestCredentials.devSeedPassword()))
                .retrieve().toEntity(String.class);
        try {
            JsonNode body = objectMapper.readTree(resp.getBody());
            JsonNode token = body.get("accessToken");
            assertNotNull(token, "login failed for " + email + ": " + resp.getBody());
            return token.asText();
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    @Test
    void prometheusMatcherMatrixAndHealthStaysPublic() {
        assertEquals(401, get("/actuator/prometheus", null).getStatusCode().value(),
                "unauthenticated prometheus must be 401");

        String platform = login("platform@truereport.test");
        String workshopAdmin = login("admin.a@truereport.test");
        String technician = login("tech.a@truereport.test");
        var loginJwt = jwtService.decode(platform);

        // M6-08: login emits PLATFORM_OWNER and the matcher now accepts it.
        assertEquals(200, get("/actuator/prometheus", platform).getStatusCode().value(),
                "PLATFORM_OWNER prometheus must be 200");

        // Legacy-claim grace: hand-issued PLATFORM_ADMIN token keeps 200.
        String legacy = jwtService.issueAccess(
                java.util.UUID.fromString(loginJwt.getClaimAsString("uid")),
                loginJwt.getSubject(), "PLATFORM_ADMIN", null,
                java.util.UUID.fromString(loginJwt.getClaimAsString("sid")));
        ResponseEntity<String> ok = get("/actuator/prometheus", legacy);
        assertEquals(200, ok.getStatusCode().value(),
                "legacy PLATFORM_ADMIN prometheus must be 200");
        assertNotNull(ok.getBody());

        // BILLING / SUPPORT_RO stay denied (only OWNER was added).
        String billing = jwtService.issueAccess(
                java.util.UUID.fromString(loginJwt.getClaimAsString("uid")),
                loginJwt.getSubject(), "PLATFORM_BILLING", null,
                java.util.UUID.fromString(loginJwt.getClaimAsString("sid")));
        assertEquals(403, get("/actuator/prometheus", billing).getStatusCode().value(),
                "PLATFORM_BILLING prometheus must stay 403");
        String support = jwtService.issueAccess(
                java.util.UUID.fromString(loginJwt.getClaimAsString("uid")),
                loginJwt.getSubject(), "PLATFORM_SUPPORT_RO", null,
                java.util.UUID.fromString(loginJwt.getClaimAsString("sid")));
        assertEquals(403, get("/actuator/prometheus", support).getStatusCode().value(),
                "PLATFORM_SUPPORT_RO prometheus must stay 403");

        assertEquals(403, get("/actuator/prometheus", workshopAdmin).getStatusCode().value(),
                "WORKSHOP_ADMIN prometheus must be 403");
        assertEquals(403, get("/actuator/prometheus", technician).getStatusCode().value(),
                "TECHNICIAN prometheus must be 403");

        // M6-08: /actuator/health is the public uptime target (spec §C/§H:
        // external pinger on health; §F adds no new uptime endpoint).
        ResponseEntity<String> health = get("/actuator/health", null);
        assertEquals(200, health.getStatusCode().value(), "health must stay public");
        assertNotNull(health.getBody());
        assertEquals("UP", readStatus(health.getBody()), "health must report UP");
    }

    private String readStatus(String body) {
        try {
            return objectMapper.readTree(body).path("status").asText();
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }
}
