package com.truereport.demo;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M7-04 platform refresh action over HTTP: unauthenticated 401, a workshop
 * token 403 (the {@code /api/v1/platform/**} matcher plus @PreAuthorize), a
 * PLATFORM_OWNER token 200, and the refreshed demo tenant can really log in
 * with the configured demo password. Cleans its committed demo rows up.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PlatformDemoEndpointIntegrationTest {

    private static final String DEMO_PASSWORD = "Truereport#Demo123";
    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ADMIN_EMAIL = "demo.ep.admin." + RUN + "@demo.test";
    private static final String TECH_EMAIL = "demo.ep.tech." + RUN + "@demo.test";

    @DynamicPropertySource
    static void demoProperties(DynamicPropertyRegistry registry) {
        registry.add("truereport.demo.slug", () -> "demo-ep-" + RUN);
        registry.add("truereport.demo.password", () -> DEMO_PASSWORD);
        registry.add("truereport.demo.admin-email", () -> ADMIN_EMAIL);
        registry.add("truereport.demo.technician-email", () -> TECH_EMAIL);
    }

    @LocalServerPort
    private int port;

    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private DemoOrgWiper wiper;

    private String demoOrgId;

    @AfterEach
    void cleanUp() {
        if (demoOrgId == null) {
            return;
        }
        wiper.wipe(UUID.fromString(demoOrgId));
        String orgHex = demoOrgId.replace("-", "");
        String branchScope = "SELECT id FROM workshops WHERE organisation_id = UNHEX('" + orgHex + "')";
        jdbc.update("DELETE FROM refresh_tokens WHERE user_id IN "
                + "(SELECT id FROM users WHERE email_normalized IN (?, ?))", ADMIN_EMAIL, TECH_EMAIL);
        jdbc.update("DELETE FROM subscription_events WHERE subscription_id IN "
                + "(SELECT id FROM subscriptions WHERE organisation_id = UNHEX(?))", orgHex);
        jdbc.update("DELETE FROM subscriptions WHERE organisation_id = UNHEX(?)", orgHex);
        jdbc.update("DELETE FROM workshop_memberships WHERE workshop_id IN (" + branchScope + ")");
        jdbc.update("DELETE FROM organisation_memberships WHERE organisation_id = UNHEX(?)", orgHex);
        jdbc.update("DELETE FROM workshops WHERE organisation_id = UNHEX(?)", orgHex);
        jdbc.update("DELETE FROM users WHERE email_normalized IN (?, ?)", ADMIN_EMAIL, TECH_EMAIL);
        jdbc.update("DELETE FROM organisations WHERE id = UNHEX(?)", orgHex);
    }

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private JsonNode call(String method, String path, String token, Object body) {
        try {
            var request = client().method(HttpMethod.valueOf(method)).uri(path);
            if (token != null) {
                request.header("Authorization", "Bearer " + token);
            }
            if (body != null) {
                request.contentType(MediaType.APPLICATION_JSON).body(body);
            }
            ResponseEntity<String> response = request.retrieve().toEntity(String.class);
            return parse(response.getBody());
        } catch (HttpStatusCodeException exception) {
            return parse(exception.getResponseBodyAsString());
        }
    }

    private int status(String method, String path, String token, Object body) {
        try {
            var request = client().method(HttpMethod.valueOf(method)).uri(path);
            if (token != null) {
                request.header("Authorization", "Bearer " + token);
            }
            if (body != null) {
                request.contentType(MediaType.APPLICATION_JSON).body(body);
            }
            return request.retrieve().toBodilessEntity().getStatusCode().value();
        } catch (HttpStatusCodeException exception) {
            return exception.getStatusCode().value();
        }
    }

    private JsonNode parse(String body) {
        if (body == null || body.isBlank()) {
            return null;
        }
        try {
            return objectMapper.readTree(body);
        } catch (Exception exception) {
            return null;
        }
    }

    private String tokenOf(String email) {
        JsonNode login = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()));
        assertNotNull(login, "login response");
        assertTrue(login.hasNonNull("accessToken"), "login succeeded for " + email);
        return login.get("accessToken").asText();
    }

    @Test
    void ownerOnlyRefreshAndDemoLogin() {
        assertEquals(401, status("POST", "/api/v1/platform/demo/refresh", null, null));
        String workshopToken = tokenOf("admin.a@truereport.test");
        assertEquals(403, status("POST", "/api/v1/platform/demo/refresh", workshopToken, null),
                "a workshop admin never triggers the demo refresh");

        String ownerToken = tokenOf("platform@truereport.test");
        JsonNode refreshed = call("POST", "/api/v1/platform/demo/refresh", ownerToken, null);
        assertNotNull(refreshed, "owner refresh response");
        demoOrgId = refreshed.get("organisationId").asText();
        assertTrue(refreshed.get("jobs").asInt() >= 3);

        // The demo credentials really open a session.
        JsonNode login = call("POST", "/api/v1/auth/login", null,
                Map.of("email", ADMIN_EMAIL, "password", DEMO_PASSWORD));
        assertNotNull(login);
        assertTrue(login.hasNonNull("accessToken"), "demo admin logs in");
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM organisations WHERE id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND is_demo = TRUE", Integer.class, demoOrgId));
    }
}
