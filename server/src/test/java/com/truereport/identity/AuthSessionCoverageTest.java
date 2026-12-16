package com.truereport.identity;

import com.truereport.identity.api.AuthResponse;
import com.truereport.shared.error.ApiException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (auth/session): session lifecycle branches the lockout tests
 * do not reach — refresh rotation + reuse detection, expired refresh,
 * logout / logout-all, change-password guards and session revocation,
 * TOTP-disabled configuration, role resolution failures, and /me.
 * Behaviour assertions against the DB (counters, audit rows, token rows),
 * not line-touching.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class AuthSessionCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = "QaSession#2026!";
    private static final String NEW_PASSWORD = "QaSession#2027!";

    @Autowired
    private AuthService auth;
    @Autowired
    private UserRepository users;
    @Autowired
    private RefreshTokenRepository refreshTokens;
    @Autowired
    private PasswordEncoder encoder;
    @Autowired
    private JdbcTemplate jdbc;

    @LocalServerPort
    private int port;

    private final List<UUID> fixtureIds = new ArrayList<>();

    private User platformUser(String suffix) {
        User user = new User("qa.sess" + suffix + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "Session Fixture " + suffix);
        user.setStatus(UserStatus.ACTIVE);
        user.setPlatformRole("OWNER");
        fixtureIds.add(users.save(user).getId());
        return user;
    }

    private User plainUser(String suffix) {
        User user = new User("qa.sess" + suffix + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "Plain Fixture " + suffix);
        user.setStatus(UserStatus.ACTIVE);
        fixtureIds.add(users.save(user).getId());
        return user;
    }

    private String codeOf(Runnable action) {
        try {
            action.run();
            fail("expected ApiException");
            return null;
        } catch (ApiException e) {
            return e.code();
        }
    }

    private int auditCount(UUID userId, String action) {
        Integer n = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE actor_user_id = ? AND action_code = ?",
                Integer.class, userId.toString(), action);
        return n == null ? 0 : n;
    }

    @Test
    void unknownAndWrongCredentialsAreIndistinguishableAndAudited() {
        assertEquals("AUTH_INVALID_CREDENTIALS",
                codeOf(() -> auth.login("qa.nobody." + RUN + "@truereport.test", PASSWORD)));

        User user = platformUser("wrong");
        assertEquals("AUTH_INVALID_CREDENTIALS",
                codeOf(() -> auth.login(user.getEmail(), "Wrong#0000!")));
        User saved = users.findById(user.getId()).orElseThrow();
        assertEquals(1, saved.getFailedLoginCount(), "failure must persist");
        assertTrue(auditCount(user.getId(), "LOGIN_FAILED") >= 1);
    }

    @Test
    void refreshRotatesAndReuseRevokesTheFamily() {
        User user = platformUser("rot");
        AuthResponse first = auth.login(user.getEmail(), PASSWORD);
        assertNotNull(first.refreshToken());

        AuthResponse second = auth.refresh(first.refreshToken());
        assertNotEquals(first.refreshToken(), second.refreshToken(), "rotation issues a new token");

        assertEquals("AUTH_REFRESH_REUSED", codeOf(() -> auth.refresh(first.refreshToken())));
        // Family revoked: even the fresh token is dead now.
        String afterReuse = codeOf(() -> auth.refresh(second.refreshToken()));
        assertTrue(afterReuse.equals("AUTH_REFRESH_REUSED") || afterReuse.equals("AUTH_TOKEN_INVALID"),
                afterReuse);
    }

    @Test
    void refreshRejectsUnknownAndExpiredTokens() {
        assertEquals("AUTH_TOKEN_INVALID", codeOf(() -> auth.refresh("not-a-real-token")));

        User user = platformUser("exp");
        AuthResponse login = auth.login(user.getEmail(), PASSWORD);
        jdbc.update("UPDATE refresh_tokens SET expires_at = DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 DAY) "
                + "WHERE user_id = UNHEX(REPLACE(?, '-', ''))", user.getId().toString());
        assertEquals("AUTH_TOKEN_EXPIRED", codeOf(() -> auth.refresh(login.refreshToken())));
    }

    @Test
    void logoutKillsOneSessionLogoutAllKillsEverySession() {
        User user = platformUser("out");
        AuthResponse a = auth.login(user.getEmail(), PASSWORD);
        AuthResponse b = auth.login(user.getEmail(), PASSWORD);

        UUID sessionA = refreshTokens.findByUserId(user.getId()).stream()
                .filter(t -> t.getRevokedAt() == null)
                .findFirst().orElseThrow().getId();
        auth.logout(user.getId(), sessionA);
        assertTrue(auditCount(user.getId(), "LOGOUT") >= 1);
        // The other session still rotates.
        assertNotNull(auth.refresh(b.refreshToken()).refreshToken());

        auth.logout(user.getId(), null); // null session: no-op, must not throw

        auth.logoutAll(user.getId());
        assertTrue(auditCount(user.getId(), "LOGOUT_ALL") >= 1);
        String code = codeOf(() -> auth.refresh(a.refreshToken()));
        assertTrue(code.equals("AUTH_REFRESH_REUSED") || code.equals("AUTH_TOKEN_INVALID"), code);
    }

    @Test
    void changePasswordGuardsAndRevokesOtherSessionsOnly() {
        User user = platformUser("pw");
        AuthResponse first = auth.login(user.getEmail(), PASSWORD);
        AuthResponse second = auth.login(user.getEmail(), PASSWORD);
        UUID keepSession = refreshTokens.findByUserId(user.getId()).stream()
                .filter(t -> t.getRevokedAt() == null)
                .map(RefreshToken::getId)
                .reduce((x, y) -> y).orElseThrow();

        assertEquals("PASSWORD_CURRENT_INVALID", codeOf(
                () -> auth.changePassword(user.getId(), keepSession, "Wrong#0000!", NEW_PASSWORD)));
        assertEquals("PASSWORD_UNCHANGED", codeOf(
                () -> auth.changePassword(user.getId(), keepSession, PASSWORD, PASSWORD)));
        assertEquals("PASSWORD_POLICY_VIOLATION", codeOf(
                () -> auth.changePassword(user.getId(), keepSession, PASSWORD, "short")));

        auth.changePassword(user.getId(), keepSession, PASSWORD, NEW_PASSWORD);
        assertTrue(auditCount(user.getId(), "PASSWORD_CHANGED") >= 1);

        // Old password no longer works; new password does.
        assertEquals("AUTH_INVALID_CREDENTIALS",
                codeOf(() -> auth.login(user.getEmail(), PASSWORD)));
        assertNotNull(auth.login(user.getEmail(), NEW_PASSWORD).accessToken());

        // The kept session still refreshes; the other was revoked at change time.
        assertNotNull(auth.refresh(second.refreshToken()).refreshToken());
        String dead = codeOf(() -> auth.refresh(first.refreshToken()));
        assertTrue(dead.equals("AUTH_REFRESH_REUSED") || dead.equals("AUTH_TOKEN_INVALID"), dead);
    }

    @Test
    void totpEndpointsRefuseWhenTwoFactorIsDisabledByConfiguration() {
        User user = platformUser("totp");
        assertEquals("TOTP_DISABLED", codeOf(() -> auth.enrollTotp(user.getId())));
        assertEquals("TOTP_DISABLED", codeOf(() -> auth.confirmTotp(user.getId(), "123456")));
        assertEquals("TOTP_DISABLED", codeOf(() -> auth.regenerateRecoveryCodes(user.getId())));
        assertEquals("AUTH_2FA_INVALID", codeOf(() -> auth.verifyTwoFactor("garbage", "123456")));
    }

    @Test
    void loginWithoutAnyMembershipIsForbidden() {
        User user = plainUser("nomem");
        ApiException thrown = assertThrows(ApiException.class,
                () -> auth.login(user.getEmail(), PASSWORD));
        assertEquals(HttpStatus.FORBIDDEN, thrown.status());
        assertEquals("NO_WORKSHOP_MEMBERSHIP", thrown.code());
    }

    @Test
    void disabledAccountCannotLoginEvenWithCorrectPassword() {
        User user = platformUser("dis");
        user.setStatus(UserStatus.DISABLED);
        users.save(user);
        assertEquals("AUTH_INVALID_CREDENTIALS",
                codeOf(() -> auth.login(user.getEmail(), PASSWORD)));
    }

    @Test
    void meEndpointReturnsIdentityAndRejectsAnonymous() {
        User user = platformUser("me");
        AuthResponse login = auth.login(user.getEmail(), PASSWORD);

        RestClient client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        var me = client.get().uri("/api/v1/auth/me")
                .header("Authorization", "Bearer " + login.accessToken())
                .retrieve().body(String.class);
        assertTrue(me.contains(user.getEmail()), me);
        assertTrue(me.contains("Session Fixture me"), me);

        try {
            client.get().uri("/api/v1/auth/me").retrieve().body(String.class);
            fail("anonymous /me must 401");
        } catch (HttpClientErrorException e) {
            assertEquals(401, e.getStatusCode().value());
        }

        assertEquals(user.getEmail(), auth.me(user.getId()).email());
        assertTrue(auth.memberships(user.getId()).isEmpty(),
                "platform admin fixture has no workshop memberships");
    }

    @AfterEach
    void cleanup() {
        for (UUID id : fixtureIds) {
            try {
                jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
                jdbc.update("DELETE FROM platform_audit_events WHERE actor_user_id = ?",
                        id.toString());
                jdbc.update("DELETE FROM audit_events WHERE actor_user_id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
                jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
            } catch (RuntimeException ignored) {
            }
        }
        fixtureIds.clear();
    }
}
