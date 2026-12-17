package com.truereport.push;

import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-07: the per-user sliding window - a user's budget is independent of
 * every other user, refills after the window, and 0/negative disables it.
 */
class PushRateLimiterTest {

    private static final Instant NOW = Instant.parse("2026-12-18T10:00:00Z");

    @Test
    void blocksOnceThePerMinuteBudgetIsSpentAndRefillsAfterTheWindow() {
        MutableClock clock = new MutableClock(NOW);
        PushRateLimiter limiter = new PushRateLimiter(2, clock);
        UUID user = UUID.randomUUID();

        assertTrue(limiter.allows(user));
        assertTrue(limiter.allows(user));
        assertFalse(limiter.allows(user), "third send inside the window is limited");

        clock.now = NOW.plusSeconds(61);
        assertTrue(limiter.allows(user), "the window slid past the first attempts");
    }

    @Test
    void eachUserHasTheirOwnWindow() {
        PushRateLimiter limiter = new PushRateLimiter(1, Clock.fixed(NOW, ZoneOffset.UTC));

        assertTrue(limiter.allows(UUID.randomUUID()));
        assertTrue(limiter.allows(UUID.randomUUID()));
    }

    @Test
    void zeroOrNegativeDisablesTheLimit() {
        assertTrue(new PushRateLimiter(0, Clock.fixed(NOW, ZoneOffset.UTC))
                .allows(UUID.randomUUID()));
        assertTrue(new PushRateLimiter(-1, Clock.fixed(NOW, ZoneOffset.UTC))
                .allows(UUID.randomUUID()));
    }

    private static final class MutableClock extends Clock {
        private Instant now;

        private MutableClock(Instant now) {
            this.now = now;
        }

        @Override
        public ZoneOffset getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(java.time.ZoneId zone) {
            return this;
        }

        @Override
        public Instant instant() {
            return now;
        }
    }
}
