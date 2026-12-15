package com.truereport.shared.security;

import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M0-07 real-chain proof with lowered budgets: the login bucket 429s
 * with the RATE_LIMITED envelope + Retry-After, the password-request
 * bucket preserves M0-06's neutral 202s until its own budget, and
 * /actuator/health stays public. Single method because the in-memory
 * buckets are shared across the cached context.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "management.health.mail.enabled=false",
        "truereport.auth.rate-limit.login-max-attempts=3",
        "truereport.auth.rate-limit.password-request-max-attempts=2",
})
class AuthRateLimitIntegrationTest {

    @LocalServerPort
    private int port;

    private RestClient client() {
        // SimpleClientHttpRequestFactory has no 429/Retry-After auto-retry:
        // the default HttpClient5 factory would sleep ~600s per intended
        // breach before returning the 429 this test asserts on.
        var factory = new org.springframework.http.client.SimpleClientHttpRequestFactory();
        factory.setReadTimeout(15_000);
        return RestClient.builder().baseUrl("http://localhost:" + port)
                .requestFactory(factory).build();
    }

    private ResponseEntity<String> call(String method, String path, Object body) {
        if ("GET".equals(method)) {
            return client().get().uri(path).retrieve()
                    .onStatus(status -> true, (request, response) -> {
                    }).toEntity(String.class);
        }
        return client().post().uri(path).contentType(MediaType.APPLICATION_JSON)
                .body(body).retrieve()
                .onStatus(status -> true, (request, response) -> {
                }).toEntity(String.class);
    }

    @Test
    void loginAndPasswordRequestBucketsLimitWithProblemEnvelope() {
        // Health stays public (this filter must not touch it).
        assertEquals(200, call("GET", "/actuator/health", null).getStatusCode().value());

        // Fixture login consumes 1 of the 3 login-bucket attempts.
        ResponseEntity<String> fixtureLogin = call("POST", "/api/v1/auth/login",
                Map.of("email", "platform@truereport.test",
                        "password", TestCredentials.devSeedPassword()));
        assertEquals(200, fixtureLogin.getStatusCode().value(), fixtureLogin.getBody());

        // Two more attempts pass through to auth (401 bad credentials)...
        for (int i = 0; i < 2; i++) {
            assertEquals(401, call("POST", "/api/v1/auth/login",
                    Map.of("email", "nobody@truereport.test", "password", "Whatever#1234"))
                    .getStatusCode().value());
        }
        // ...the fourth login attempt from this IP is throttled.
        ResponseEntity<String> blocked = call("POST", "/api/v1/auth/login",
                Map.of("email", "platform@truereport.test",
                        "password", TestCredentials.devSeedPassword()));
        assertEquals(429, blocked.getStatusCode().value(), blocked.getBody());
        assertTrue(blocked.getBody().contains("\"code\":\"RATE_LIMITED\""), blocked.getBody());
        assertTrue(blocked.getBody().contains("\"messageKey\":\"error.rateLimited\""), blocked.getBody());
        assertTrue(blocked.getBody().contains("\"status\":429"), blocked.getBody());
        assertNotNull(blocked.getHeaders().getFirst("Retry-After"));

        // Password-request bucket: M0-06 neutral 202s preserved until its budget.
        for (int i = 0; i < 2; i++) {
            ResponseEntity<String> resp = call("POST", "/api/v1/auth/password/request",
                    Map.of("email", "nobody@truereport.test"));
            assertEquals(202, resp.getStatusCode().value(), resp.getBody());
            assertEquals("{}", resp.getBody().trim());
        }
        ResponseEntity<String> blockedReset = call("POST", "/api/v1/auth/password/request",
                Map.of("email", "nobody@truereport.test"));
        assertEquals(429, blockedReset.getStatusCode().value(), blockedReset.getBody());
        assertTrue(blockedReset.getBody().contains("\"code\":\"RATE_LIMITED\""), blockedReset.getBody());
    }
}
