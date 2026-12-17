package com.truereport.shared.security;

import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-02: per-key token bucket - burst allowed, refill over time, isolation
 * between keys (M5-enterprise §E abuse limits).
 */
class ApiKeyRateLimiterTest {

    private static final Instant T0 = Instant.parse("2026-12-17T10:00:00Z");

    @Test
    void allowsTheBurstThenRefillsOverTime() {
        ApiKeyRateLimiter limiter = new ApiKeyRateLimiter(2, Clock.fixed(T0, ZoneOffset.UTC));
        String key = "credential-one";

        assertTrue(limiter.acquire(key, T0).allowed());
        assertTrue(limiter.acquire(key, T0).allowed());
        ApiKeyRateLimiter.Decision denied = limiter.acquire(key, T0);
        assertFalse(denied.allowed());
        assertTrue(denied.retryAfterSeconds() >= 1, "retry-after must be positive");

        // 2 permits per minute = one token back after 30s.
        assertTrue(limiter.acquire(key, T0.plusSeconds(30)).allowed());
        assertFalse(limiter.acquire(key, T0.plusSeconds(30)).allowed());

        // Buckets are per credential: another key starts full.
        assertTrue(limiter.acquire("credential-two", T0).allowed());
    }
}
