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
 * M0-04 (spec §L item 2): /actuator/prometheus is PLATFORM_ADMIN-only.
 * Unauthenticated -> 401, wrong role -> 403, platform admin -> 200;
 * /actuator/health stays public. Statuses pinned to
 * SecurityProblemWriter (401 UNAUTHENTICATED / 403 FORBIDDEN).
 *
 * M2-01 consequence (pinned deliberately): login now emits PLATFORM_OWNER,
 * and the prometheus matcher intentionally still requires the legacy
 * PLATFORM_ADMIN authority — new-claim OWNER tokens get 403 there until a
 * follow-up widens the matcher. Legacy-claim tokens keep 200 (grace).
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
    void prometheusRequiresPlatformAdminAndHealthStaysPublic() {
        assertEquals(401, get("/actuator/prometheus", null).getStatusCode().value(),
                "unauthenticated prometheus must be 401");

        String platform = login("platform@truereport.test");
        String workshopAdmin = login("admin.a@truereport.test");
        String technician = login("tech.a@truereport.test");

        // M2-01: fresh login claims PLATFORM_OWNER; prometheus matcher is
        // intentionally unchanged, so this is 403 until the follow-up widens it.
        assertEquals(403, get("/actuator/prometheus", platform).getStatusCode().value(),
                "PLATFORM_OWNER prometheus is 403 (matcher unchanged in M2-01)");

        // Legacy-claim grace: hand-issued PLATFORM_ADMIN token keeps 200.
        var loginJwt = jwtService.decode(platform);
        String legacy = jwtService.issueAccess(
                java.util.UUID.fromString(loginJwt.getClaimAsString("uid")),
                loginJwt.getSubject(), "PLATFORM_ADMIN", null,
                java.util.UUID.fromString(loginJwt.getClaimAsString("sid")));
        ResponseEntity<String> ok = get("/actuator/prometheus", legacy);
        assertEquals(200, ok.getStatusCode().value(),
                "legacy PLATFORM_ADMIN prometheus must be 200");
        assertNotNull(ok.getBody());
        assertEquals(403, get("/actuator/prometheus", workshopAdmin).getStatusCode().value(),
                "WORKSHOP_ADMIN prometheus must be 403");
        assertEquals(403, get("/actuator/prometheus", technician).getStatusCode().value(),
                "TECHNICIAN prometheus must be 403");

        assertEquals(200, get("/actuator/health", null).getStatusCode().value(),
                "health must stay public");
    }
}
