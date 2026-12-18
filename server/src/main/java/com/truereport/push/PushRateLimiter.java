package com.truereport.push;

import com.truereport.shared.ratelimit.InMemoryRateLimitStore;
import com.truereport.shared.ratelimit.RateLimitStore;

import java.time.Clock;
import java.time.Duration;
import java.util.UUID;

/**
 * M5-07: sliding one-minute window per user in front of the push fan-out - one
 * noisy event loop can never hammer a device (and the FCM quota) many times a
 * second. M6-06 moved the window into the shared {@link RateLimitStore} (key
 * {@code push:<userId>}): per instance by default, shareable across instances
 * with {@code RATE_LIMIT_STORE=jdbc}. {@code perMinute <= 0} disables it.
 */
class PushRateLimiter {

    private static final Duration WINDOW = Duration.ofMinutes(1);

    private final int perMinute;
    private final RateLimitStore rateLimitStore;

    PushRateLimiter(int perMinute, Clock clock) {
        this(perMinute, new InMemoryRateLimitStore(clock));
    }

    PushRateLimiter(int perMinute, RateLimitStore rateLimitStore) {
        this.perMinute = perMinute;
        this.rateLimitStore = rateLimitStore;
    }

    boolean allows(UUID userId) {
        if (perMinute <= 0 || userId == null) {
            return true;
        }
        return rateLimitStore.hit("push:" + userId, WINDOW, perMinute).allowed();
    }
}
