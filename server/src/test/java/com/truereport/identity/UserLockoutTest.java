package com.truereport.identity;

import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Pure domain rules for the login lockout (QC-1). The persistence half —
 * counters surviving the 401 throw — is covered by {@link LoginLockoutIT}.
 */
class UserLockoutTest {

    private static LocalDateTime now() {
        return LocalDateTime.now(ZoneOffset.UTC);
    }

    private static User user() {
        return new User("lock.probe@truereport.test", "hash", "Lock Probe");
    }

    @Test
    void fourFailuresDoNotLock() {
        User user = user();
        for (int i = 0; i < 4; i++) {
            user.recordLoginFailure(now());
            assertFalse(user.isLocked(now()));
        }
        assertEquals(4, user.getFailedLoginCount());
        assertNull(user.getLockedUntil());
    }

    @Test
    void fifthFailureLocksForFifteenMinutes() {
        User user = user();
        LocalDateTime start = now();
        for (int i = 0; i < 5; i++) {
            user.recordLoginFailure(start);
        }
        assertTrue(user.isLocked(start));
        assertEquals(start.plusMinutes(15), user.getLockedUntil());
        assertTrue(user.isLocked(start.plusMinutes(14)));
        assertFalse(user.isLocked(start.plusMinutes(15).plusSeconds(1)));
    }

    @Test
    void successClearsFailures() {
        User user = user();
        for (int i = 0; i < 5; i++) {
            user.recordLoginFailure(now());
        }
        assertTrue(user.isLocked(now()));
        user.clearLoginFailures();
        assertEquals(0, user.getFailedLoginCount());
        assertFalse(user.isLocked(now()));
    }

    @Test
    void totpFailuresLockIndependently() {
        User user = user();
        for (int i = 0; i < 4; i++) {
            user.recordTotpFailure(now());
        }
        assertFalse(user.isLocked(now()));
        user.recordTotpFailure(now());
        assertTrue(user.isLocked(now()));
    }
}
