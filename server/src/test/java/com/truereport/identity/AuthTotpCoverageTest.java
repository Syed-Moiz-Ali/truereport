package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.error.ApiException;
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

import java.time.Instant;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (identity): admin TOTP lifecycle with
 * {@code truereport.auth.admin-totp.required=true} — enrollment, confirm
 * (wrong then right code), recovery-code generation/regeneration,
 * login challenge, verify success/replay/wrong/garbage/purpose-mismatch,
 * recovery-code consumption, locked-account and disabled-account
 * branches, and role guards (technician enroll forbidden). All seeded
 * users are reset in cleanup.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@org.springframework.test.annotation.DirtiesContext(classMode = org.springframework.test.annotation.DirtiesContext.ClassMode.AFTER_CLASS)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.auth.admin-totp.required=true",
})
class AuthTotpCoverageTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private AuthService auth;
    @Autowired
    private TotpService totpService;
    @Autowired
    private UserRepository users;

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

    private JsonNode login(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()));
    }

    private String userIdOf(String email) {
        return jdbc.queryForObject("SELECT HEX(id) FROM users WHERE email = ?",
                String.class, email);
    }

    private static String dashed(String hex) {
        return hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-"
                + hex.substring(12, 16) + "-" + hex.substring(16, 20) + "-" + hex.substring(20);
    }

    private UUID userUuid(String email) {
        return UUID.fromString(dashed(userIdOf(email)));
    }

    private int auditCount(UUID userId, String action) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE actor_user_id = ? "
                        + "AND action_code = ?", Integer.class, userId.toString(), action);
        return count == null ? 0 : count;
    }

    private void resetUser(String email) {
        jdbc.update("""
                UPDATE users SET totp_enabled = FALSE, totp_secret_enc = NULL,
                    totp_last_step = NULL, totp_failed_count = 0, failed_login_count = 0,
                    locked_until = NULL, status = 'ACTIVE'
                WHERE email = ?
                """, email);
        jdbc.update("DELETE FROM totp_recovery_codes WHERE user_id = "
                + "(SELECT id FROM users WHERE email = ?)", email);
    }

    private void expectFail(String code, int status, Runnable action) {
        try {
            action.run();
            fail("expected " + status + " " + code);
        } catch (HttpClientErrorException e) {
            assertEquals(status, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains(code), e.getResponseBodyAsString());
        }
    }

    private String wrongCodeFor(String secret) {
        String real = totpService.currentCode(secret, Instant.now());
        return "000000".equals(real) ? "111111" : "000000";
    }

    @BeforeEach
    void resetAll() {
        resetUser("platform.b@truereport.test");
        resetUser("admin.a@truereport.test");
        resetUser("admin.b@truereport.test");
        resetUser("tech.a@truereport.test");
    }

    @Test
    void enrollConfirmChallengeVerifyAndRecoveryLifecycle() {
        String email = "platform.b@truereport.test";
        UUID userId = userUuid(email);
        JsonNode initial = login(email);
        assertNotNull(initial.path("accessToken").asText(null));
        String access = initial.path("accessToken").asText();

        JsonNode enrolled = json("POST", "/api/v1/auth/2fa/enroll", access, null);
        String secret = enrolled.path("secret").asText();
        assertEquals(32, secret.length());
        assertTrue(enrolled.path("otpauthUri").asText().contains(secret));

        // Recovery codes cannot be generated before confirmation.
        ApiException notEnabled = assertThrows(ApiException.class,
                () -> auth.regenerateRecoveryCodes(userId));
        assertEquals("TOTP_NOT_ENABLED", notEnabled.code());

        String wrong = wrongCodeFor(secret);
        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/confirm",
                access, Map.of("code", wrong)));
        assertTrue(auditCount(userId, "TOTP_CONFIRM_FAILED") >= 1);

        JsonNode codes = json("POST", "/api/v1/auth/2fa/confirm", access,
                Map.of("code", totpService.currentCode(secret, Instant.now())));
        assertEquals(10, codes.path("recoveryCodes").size(), codes.toString());
        String recovery = codes.path("recoveryCodes").get(0).asText();
        assertEquals(11, recovery.length(), "XXXXX-XXXXX shape: " + recovery);

        expectFail("TOTP_ALREADY_ENABLED", 409,
                () -> raw("POST", "/api/v1/auth/2fa/enroll", access, null));

        // Login now challenges instead of issuing tokens.
        JsonNode challenge = login(email);
        assertEquals(true, challenge.path("requiresTwoFactor").asBoolean(), challenge.toString());
        assertNull(challenge.path("accessToken").asText(null));
        String challengeToken = challenge.path("challengeToken").asText();
        assertTrue(auditCount(userId, "LOGIN_2FA_REQUIRED") >= 1);

        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", "garbage", "code", "123456")));
        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", access, "code", "123456")));
        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challengeToken, "code", wrongCodeFor(secret))));
        assertTrue(auditCount(userId, "TOTP_FAILED") >= 1);

        // Confirm consumed the current step; verify with the next step's code
        // (inside the +/-1 window, ahead of the last accepted step).
        String goodCode = totpService.currentCode(secret, Instant.now().plusSeconds(30));
        JsonNode verified = json("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challengeToken, "code", goodCode));
        assertNotNull(verified.path("accessToken").asText(null));
        assertTrue(auditCount(userId, "TOTP_SUCCEEDED") >= 1);

        // Replaying the same step is rejected on a fresh challenge.
        String challenge2 = login(email).path("challengeToken").asText();
        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challenge2, "code", goodCode)));

        // Recovery code works once, then is consumed.
        JsonNode viaRecovery = json("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challenge2, "code", recovery));
        assertNotNull(viaRecovery.path("accessToken").asText(null));
        String challenge3 = login(email).path("challengeToken").asText();
        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challenge3, "code", recovery)));

        // Regeneration invalidates the remaining old codes.
        String secondRecovery = codes.path("recoveryCodes").get(1).asText();
        JsonNode regenerated = json("POST", "/api/v1/auth/2fa/recovery-codes",
                viaRecovery.path("accessToken").asText(), null);
        assertEquals(10, regenerated.path("recoveryCodes").size());
        String challenge4 = login(email).path("challengeToken").asText();
        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challenge4, "code", secondRecovery)));
        String freshRecovery = regenerated.path("recoveryCodes").get(0).asText();
        JsonNode viaFresh = json("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challenge4, "code", freshRecovery));
        assertNotNull(viaFresh.path("accessToken").asText(null));
    }

    @Test
    void lockedAndDisabledAccountsFailVerification() {
        // Workshop-admin enroll path (hasRole branch) via the service.
        UUID adminA = userUuid("admin.a@truereport.test");
        var enrollment = auth.enrollTotp(adminA);
        auth.confirmTotp(adminA, totpService.currentCode(enrollment.secret(), Instant.now()));
        String challenge = login("admin.a@truereport.test").path("challengeToken").asText();
        assertTrue(!challenge.isBlank());

        jdbc.update("UPDATE users SET locked_until = DATE_ADD(UTC_TIMESTAMP(6), INTERVAL 1 HOUR) "
                + "WHERE email = 'admin.a@truereport.test'");
        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challenge,
                        "code", totpService.currentCode(enrollment.secret(), Instant.now()))));
        assertTrue(auditCount(adminA, "TOTP_LOCKED") >= 1);

        // Disabled account: challenge issued, then the account is disabled.
        UUID adminB = userUuid("admin.b@truereport.test");
        var enrollmentB = auth.enrollTotp(adminB);
        auth.confirmTotp(adminB, totpService.currentCode(enrollmentB.secret(), Instant.now()));
        String challengeB = login("admin.b@truereport.test").path("challengeToken").asText();
        jdbc.update("UPDATE users SET status = 'DISABLED' WHERE email = 'admin.b@truereport.test'");
        expectFail("ACCOUNT_DISABLED", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challengeB,
                        "code", totpService.currentCode(enrollmentB.secret(), Instant.now()))));
    }

    @Test
    void roleAndEnrollmentGuards() {
        UUID techId = userUuid("tech.a@truereport.test");
        ApiException forbidden = assertThrows(ApiException.class, () -> auth.enrollTotp(techId));
        assertEquals("FORBIDDEN", forbidden.code());

        UUID platformId = userUuid("platform.b@truereport.test");
        ApiException notEnrolled = assertThrows(ApiException.class,
                () -> auth.confirmTotp(platformId, "123456"));
        assertEquals("TOTP_NOT_ENROLLED", notEnrolled.code());

        // Blank codes never verify and never consume recovery codes.
        var enrollment = auth.enrollTotp(platformId);
        auth.confirmTotp(platformId, totpService.currentCode(enrollment.secret(), Instant.now()));
        String challenge = login("platform.b@truereport.test").path("challengeToken").asText();
        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challenge, "code", "")));
        expectFail("AUTH_2FA_INVALID", 401, () -> raw("POST", "/api/v1/auth/2fa/verify", null,
                Map.of("challengeToken", challenge, "code", "notdigits")));
        assertEquals(10, jdbc.queryForObject(
                "SELECT COUNT(*) FROM totp_recovery_codes WHERE user_id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND used_at IS NULL", Integer.class, platformId.toString()).intValue());
    }

    @AfterEach
    void cleanup() {
        resetAll();
        for (String email : java.util.List.of("platform.b@truereport.test",
                "admin.a@truereport.test", "admin.b@truereport.test")) {
            try {
                jdbc.update("DELETE FROM platform_audit_events WHERE actor_user_id = ? "
                        + "AND action_code LIKE '%TOTP%'", dashed(userIdOf(email)));
                jdbc.update("DELETE FROM platform_audit_events WHERE actor_user_id = ? "
                        + "AND action_code = 'LOGIN_2FA_REQUIRED'",
                        dashed(userIdOf(email)));
                jdbc.update("DELETE FROM audit_events WHERE actor_user_id = "
                        + "UNHEX(REPLACE(?, '-', '')) AND action LIKE '%TOTP%'", userIdOf(email));
                jdbc.update("DELETE FROM audit_events WHERE actor_user_id = "
                        + "UNHEX(REPLACE(?, '-', '')) AND action = 'LOGIN_2FA_REQUIRED'",
                        userIdOf(email));
            } catch (RuntimeException ignored) {
            }
        }
    }
}
