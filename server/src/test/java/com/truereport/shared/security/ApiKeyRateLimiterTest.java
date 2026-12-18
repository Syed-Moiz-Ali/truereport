package com.truereport.shared.security;

import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-02: per-key token bucket - burst allowed, refill over time, isolation
 * between keys (M5-enterprise §E abuse limits). M6-06: the bucket lives in
 * the injected store, so time is moved through a mutable clock instead of
 * per-call instants (assertions unchanged).
 */
class ApiKeyRateLimiterTest {

    private static final Instant T0 = Instant.parse("2026-12-17T10:00:00Z");

    private static final class MutableClock extends Clock {
        private Instant now = T0;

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
            return now;
        }
    }

    @Test
    void allowsTheBurstThenRefillsOverTime() {
        MutableClock clock = new MutableClock();
        ApiKeyRateLimiter limiter = new ApiKeyRateLimiter(2, clock);
        String key = "credential-one";

        assertTrue(limiter.acquire(key).allowed());
        assertTrue(limiter.acquire(key).allowed());
        ApiKeyRateLimiter.Decision denied = limiter.acquire(key);
        assertFalse(denied.allowed());
        assertTrue(denied.retryAfterSeconds() >= 1, "retry-after must be positive");

        // 2 permits per minute = one token back after 30s.
        clock.now = T0.plusSeconds(30);
        assertTrue(limiter.acquire(key).allowed());
        assertFalse(limiter.acquire(key).allowed());

        // Buckets are per credential: another key starts full.
        assertTrue(limiter.acquire("credential-two").allowed());
    }
}
