package com.truereport.identity;

import com.truereport.shared.error.ApiException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.TestPropertySource;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QC-1 regression: failed logins must persist their counter even though the
 * request ends in a thrown (unchecked) {@link ApiException}. Five failures
 * lock the account for 15 minutes; a valid password during lockout still
 * returns invalid-credentials; clearing restores login.
 *
 * <p>Runs against the local dev database and removes its fixture user
 * afterwards. Not {@code @Transactional}: the point is that each login
 * commits on its own.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.MOCK)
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
class LoginLockoutTest {

    private static final String EMAIL = "qa.lockit@truereport.test";
    private static final String PASSWORD = "QaTest#2026!";
    private static final String WRONG = "Wrong#0000!";

    @Autowired
    private AuthService authService;
    @Autowired
    private UserRepository users;
    @Autowired
    private PasswordEncoder passwordEncoder;
    @Autowired
    private RefreshTokenRepository refreshTokens;

    private UUID fixtureId;

    private User fresh() {
        return users.findByEmailNormalized(User.normalizeEmail(EMAIL)).orElseThrow();
    }

    private void badLogin() {
        ApiException thrown = assertThrows(ApiException.class,
                () -> authService.login(EMAIL, WRONG));
        assertEquals("AUTH_INVALID_CREDENTIALS", thrown.code());
    }

    @AfterEach
    void cleanup() {
        purgeFixture();
        fixtureId = null;
    }

    private void purgeFixture() {
        users.findByEmailNormalized(User.normalizeEmail(EMAIL)).ifPresent(user -> {
            refreshTokens.deleteAll(refreshTokens.findByUserId(user.getId()));
            users.delete(user);
            users.flush();
        });
    }

    @Test
    void fiveBadLoginsLockTheAccount() {
        purgeFixture();
        User user = new User(EMAIL, passwordEncoder.encode(PASSWORD), "Lock IT");
        user.setStatus(UserStatus.ACTIVE);
        user.setPlatformAdmin(true);
        fixtureId = users.save(user).getId();

        for (int i = 1; i <= 4; i++) {
            badLogin();
            assertEquals(i, fresh().getFailedLoginCount(),
                    "failure counter must persist past the 401 throw (attempt " + i + ")");
            assertNull(fresh().getLockedUntil());
        }
        badLogin();
        User locked = fresh();
        assertEquals(5, locked.getFailedLoginCount());
        assertNotNull(locked.getLockedUntil(), "5th failure locks the account");
        assertTrue(locked.isLocked(LocalDateTime.now(ZoneOffset.UTC)));

        ApiException validDuringLock = assertThrows(ApiException.class,
                () -> authService.login(EMAIL, PASSWORD));
        assertEquals("AUTH_INVALID_CREDENTIALS", validDuringLock.code(),
                "lockout must not reveal whether the password was right");

        User unlocked = fresh();
        unlocked.clearLoginFailures();
        users.save(unlocked);
        assertDoesNotThrow(() -> authService.login(EMAIL, PASSWORD));
        assertEquals(0, fresh().getFailedLoginCount());
    }
}
