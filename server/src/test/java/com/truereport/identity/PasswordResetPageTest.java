package com.truereport.identity;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M0-08: GET /reset-password serves the Thymeleaf reset page (the link
 * target M0-06 mails). Missing/empty token renders the invalid state
 * immediately; a token is reflected (escaped) into the form and the
 * page posts to POST /api/v1/auth/password/reset via fetch. The JSON
 * flow itself is covered by PasswordResetIntegrationTest (M0-06).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "management.health.mail.enabled=false",
})
class PasswordResetPageTest {

    @LocalServerPort
    private int port;

    private ResponseEntity<String> get(String pathAndQuery) {
        return RestClient.builder().baseUrl("http://localhost:" + port).build()
                .get().uri(pathAndQuery)
                .retrieve().onStatus(status -> true, (request, response) -> {
                }).toEntity(String.class);
    }

    @Test
    void missingTokenShowsInvalidStateImmediately() {
        ResponseEntity<String> resp = get("/reset-password");
        assertEquals(HttpStatus.OK, resp.getStatusCode());
        String body = resp.getBody();
        assertNotNull(body);
        assertTrue(body.contains("This reset link is invalid or has expired"), body);
    }

    @Test
    void tokenRendersFormPostingToResetEndpoint() {
        ResponseEntity<String> resp = get("/reset-password?token=abcDEF123_-xyz");
        assertEquals(HttpStatus.OK, resp.getStatusCode());
        String body = resp.getBody();
        assertNotNull(body);
        assertTrue(body.contains("abcDEF123_-xyz"), "token must be reflected for the page script");
        assertTrue(body.contains("/api/v1/auth/password/reset"), "page must post to the M0-06 endpoint");
        assertTrue(body.contains("id=\"reset-new-password\""), body);
        assertTrue(body.contains("id=\"reset-confirm-password\""), body);
    }

    private void assertNotNull(String value) {
        org.junit.jupiter.api.Assertions.assertNotNull(value);
    }
}
