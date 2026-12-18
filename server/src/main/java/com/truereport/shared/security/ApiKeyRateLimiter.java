package com.truereport.shared.security;

import com.truereport.shared.ratelimit.InMemoryRateLimitStore;
import com.truereport.shared.ratelimit.RateLimitStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Duration;

/**
 * M5-02: per-credential abuse limit in front of the API-key lookup (M5-enterprise
 * §E/§J). Capacity and refill are {@code API_KEY_RATE_PER_MIN} (default 60) per
 * minute; M6-06 moved the bucket state into the shared {@link RateLimitStore}
 * (key {@code api-key:<sha256 of the presented key>}), so a second instance can
 * share it - the default store is still in-memory per instance. Buckets are
 * keyed by the hash (checked before the database lookup, so a key flood cannot
 * reach the DB) and idle buckets are evicted so the map stays bounded.
 */
@Component
public class ApiKeyRateLimiter {

    private static final Duration WINDOW = Duration.ofMinutes(1);

    /** Result of one acquisition: allowed, or the seconds until a token returns. */
    public record Decision(boolean allowed, long retryAfterSeconds) {
    }

    private final int permitsPerMinute;
    private final RateLimitStore rateLimitStore;

    @Autowired
    public ApiKeyRateLimiter(@Value("${truereport.api-key.rate-per-min:60}") int permitsPerMinute,
                             RateLimitStore rateLimitStore) {
        this.permitsPerMinute = Math.max(1, permitsPerMinute);
        this.rateLimitStore = rateLimitStore;
    }

    /** Keeps the pre-M6-06 signature for tests: its own in-memory store on the same clock. */
    public ApiKeyRateLimiter(int permitsPerMinute, Clock clock) {
        this(permitsPerMinute, new InMemoryRateLimitStore(clock));
    }

    public Decision acquire(String bucketKey) {
        RateLimitStore.Decision decision = rateLimitStore.acquire(
                "api-key:" + bucketKey, permitsPerMinute, WINDOW);
        return new Decision(decision.allowed(), decision.retryAfterSeconds());
    }
}
