package com.truereport.shared.ratelimit;

import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-06 shared contract: what BOTH store implementations promise - a fixed
 * limit per key, a reset once the window has passed, a positive retry hint and
 * independent key spaces. The in-memory store keeps the exact legacy sliding
 * algorithms; the JDBC store is a fixed-window counter, so only these shared
 * guarantees are asserted here (algorithm-specific behaviour is tested in the
 * subclasses).
 */
abstract class RateLimitStoreContract {

    protected static final Duration WINDOW = Duration.ofMinutes(1);
    protected static final Instant START = Instant.parse("2026-12-18T10:00:00Z");

    protected final MutableClock clock = new MutableClock(START);

    protected abstract RateLimitStore store();

    /** Unique per test, and namespaced for the JDBC subclass's row cleanup. */
    protected String key() {
        return keyPrefix() + UUID.randomUUID();
    }

    protected String keyPrefix() {
        return "contract-";
    }

    @Test
    void allowsUpToTheLimitAndReportsTheRemainingBudget() {
        RateLimitStore store = store();
        String key = key();

        RateLimitStore.Decision first = store.hit(key, WINDOW, 3);
        assertTrue(first.allowed());
        assertEquals(2, first.remaining());
        RateLimitStore.Decision second = store.hit(key, WINDOW, 3);
        assertTrue(second.allowed());
        assertEquals(1, second.remaining());
        RateLimitStore.Decision third = store.hit(key, WINDOW, 3);
        assertTrue(third.allowed());
        assertEquals(0, third.remaining());
    }

    @Test
    void deniesAtTheLimitWithAPositiveRetryHint() {
        RateLimitStore store = store();
        String key = key();
        for (int i = 0; i < 3; i++) {
            assertTrue(store.hit(key, WINDOW, 3).allowed());
        }

        RateLimitStore.Decision denied = store.hit(key, WINDOW, 3);
        assertFalse(denied.allowed());
        assertEquals(0, denied.remaining());
        assertTrue(denied.retryAfterSeconds() >= 1, "retry-after must be positive");
        assertTrue(denied.retryAfterSeconds() <= WINDOW.toSeconds(),
                "retry-after never exceeds the window");
    }

    @Test
    void retryHintCountsDownInsideTheWindow() {
        RateLimitStore store = store();
        String key = key();
        for (int i = 0; i < 2; i++) {
            store.hit(key, WINDOW, 2);
        }
        long first = store.hit(key, WINDOW, 2).retryAfterSeconds();
        clock.advance(Duration.ofSeconds(10));
        long second = store.hit(key, WINDOW, 2).retryAfterSeconds();
        assertTrue(second < first, "retry-after counts down: " + first + " -> " + second);
        assertTrue(second >= 1);
    }

    @Test
    void allowsAgainAfterTheWindow() {
        RateLimitStore store = store();
        String key = key();
        assertTrue(store.hit(key, WINDOW, 1).allowed());
        assertFalse(store.hit(key, WINDOW, 1).allowed());

        clock.advance(WINDOW);

        assertTrue(store.hit(key, WINDOW, 1).allowed());
    }

    @Test
    void keepsKeysIndependent() {
        RateLimitStore store = store();
        String first = key();
        String second = key();
        assertTrue(store.hit(first, WINDOW, 1).allowed());
        assertFalse(store.hit(first, WINDOW, 1).allowed());
        assertTrue(store.hit(second, WINDOW, 1).allowed());
    }

    @Test
    void tokenBucketsAllowTheBurstThenResetAfterTheWindow() {
        RateLimitStore store = store();
        String key = key();
        assertTrue(store.acquire(key, 2, WINDOW).allowed());
        assertTrue(store.acquire(key, 2, WINDOW).allowed());

        RateLimitStore.Decision denied = store.acquire(key, 2, WINDOW);
        assertFalse(denied.allowed());
        assertTrue(denied.retryAfterSeconds() >= 1);

        clock.advance(WINDOW);

        assertTrue(store.acquire(key, 2, WINDOW).allowed());
    }

    /** Settable instant, fixed UTC zone: both stores read only the clock. */
    protected static final class MutableClock extends Clock {

        private Instant instant;

        MutableClock(Instant start) {
            this.instant = start;
        }

        void advance(Duration duration) {
            instant = instant.plus(duration);
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return this;
        }

        @Override
        public Instant instant() {
            return instant;
        }
    }
}
