package com.truereport.shared.security;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * M5-02: in-memory token bucket per API credential (M5-enterprise §E/§J abuse
 * limits). Capacity and refill are {@code API_KEY_RATE_PER_MIN} (default 60)
 * per minute; state is per JVM instance and is meant to move to a shared
 * store at M6 scale. Buckets are keyed by the SHA-256 of the presented key
 * (checked before the database lookup, so a key flood cannot reach the DB).
 * Idle buckets are evicted so the map stays bounded.
 */
@Component
public class ApiKeyRateLimiter {

    static final int MAX_TRACKED_KEYS = 10_000;
    private static final Duration EVICTION_AGE = Duration.ofMinutes(1);

    /** Result of one acquisition: allowed, or the seconds until a token returns. */
    public record Decision(boolean allowed, long retryAfterSeconds) {
    }

    private static final class Bucket {
        private double tokens;
        private Instant updatedAt;

        private Bucket(double tokens, Instant updatedAt) {
            this.tokens = tokens;
            this.updatedAt = updatedAt;
        }
    }

    private final double permitsPerMinute;
    private final Clock clock;
    private final Map<String, Bucket> buckets = new ConcurrentHashMap<>();

    public ApiKeyRateLimiter(@Value("${truereport.api-key.rate-per-min:60}") int permitsPerMinute,
                             Clock clock) {
        this.permitsPerMinute = Math.max(1, permitsPerMinute);
        this.clock = clock;
    }

    public Decision acquire(String bucketKey) {
        return acquire(bucketKey, clock.instant());
    }

    /** Package-private for tests with a controlled clock. */
    Decision acquire(String bucketKey, Instant now) {
        Bucket bucket = buckets.computeIfAbsent(bucketKey,
                ignored -> new Bucket(permitsPerMinute, now));
        synchronized (bucket) {
            double elapsedSeconds = Math.max(0,
                    Duration.between(bucket.updatedAt, now).toMillis() / 1000.0);
            bucket.tokens = Math.min(permitsPerMinute,
                    bucket.tokens + elapsedSeconds * permitsPerMinute / 60.0);
            bucket.updatedAt = now;
            if (bucket.tokens < 1.0) {
                double missing = 1.0 - bucket.tokens;
                long retryAfter = (long) Math.ceil(missing * 60.0 / permitsPerMinute);
                return new Decision(false, Math.max(1, retryAfter));
            }
            bucket.tokens -= 1.0;
        }
        evictIdle(now);
        return new Decision(true, 0);
    }

    private void evictIdle(Instant now) {
        if (buckets.size() <= MAX_TRACKED_KEYS) {
            return;
        }
        Instant cutoff = now.minus(EVICTION_AGE);
        buckets.entrySet().removeIf(entry -> {
            Bucket bucket = entry.getValue();
            synchronized (bucket) {
                return bucket.updatedAt.isBefore(cutoff);
            }
        });
    }
}
