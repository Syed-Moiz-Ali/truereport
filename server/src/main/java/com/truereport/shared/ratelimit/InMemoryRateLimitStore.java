package com.truereport.shared.ratelimit;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * M6-06: the single-instance default store - the server's existing limiter
 * state moved behind {@link RateLimitStore} unchanged: sliding-window event
 * deques for {@link #hit} (the M0-07 auth filter algorithm) and token buckets
 * for {@link #acquire} (the M5-02/M5-05/M5-06 algorithm), each with the
 * bounded 10k-key eviction the limiters already had (expired entries dropped
 * once the map grows past the cap).
 *
 * <p>Every entry remembers the window it was created with, so entries from
 * limiters with different windows share one store without evicting each
 * other early. A key's window is fixed at first use - each limiter owns its
 * own key namespace.
 */
public final class InMemoryRateLimitStore implements RateLimitStore {

    public static final int DEFAULT_MAX_KEYS = 10_000;

    private final Clock clock;
    private final int maxKeys;
    private final Map<String, WindowLog> hits = new ConcurrentHashMap<>();
    private final Map<String, TokenBucket> buckets = new ConcurrentHashMap<>();

    public InMemoryRateLimitStore(Clock clock) {
        this(clock, DEFAULT_MAX_KEYS);
    }

    public InMemoryRateLimitStore(Clock clock, int maxKeys) {
        this.clock = clock;
        this.maxKeys = maxKeys;
    }

    @Override
    public Decision hit(String key, Duration window, int limit) {
        Instant now = clock.instant();
        WindowLog log = hits.computeIfAbsent(key, ignored -> new WindowLog(window));
        boolean allowed;
        long retryAfterSeconds = 0;
        int size;
        synchronized (log) {
            Instant cutoff = now.minus(log.window);
            while (!log.events.isEmpty() && !log.events.peekFirst().isAfter(cutoff)) {
                log.events.removeFirst();
            }
            allowed = log.events.size() < limit;
            if (allowed) {
                log.events.addLast(now);
            } else if (!log.events.isEmpty()) {
                retryAfterSeconds = Math.max(1,
                        Duration.between(now, log.events.peekFirst().plus(log.window)).getSeconds());
            } else {
                retryAfterSeconds = Math.max(1, log.window.getSeconds());
            }
            size = log.events.size();
        }
        evictExpiredHits(now);
        return new Decision(allowed, Math.max(0, limit - size), retryAfterSeconds);
    }

    @Override
    public Decision acquire(String key, int permits, Duration window) {
        Instant now = clock.instant();
        TokenBucket bucket = buckets.computeIfAbsent(key,
                ignored -> new TokenBucket(Math.max(1, permits), window, now));
        boolean allowed;
        long retryAfterSeconds = 0;
        double remaining;
        synchronized (bucket) {
            double windowSeconds = Math.max(1, bucket.window.toMillis() / 1000.0);
            double elapsedSeconds = Math.max(0,
                    Duration.between(bucket.updatedAt, now).toMillis() / 1000.0);
            bucket.tokens = Math.min(bucket.permits,
                    bucket.tokens + elapsedSeconds * bucket.permits / windowSeconds);
            bucket.updatedAt = now;
            if (bucket.tokens < 1.0) {
                double missing = 1.0 - bucket.tokens;
                retryAfterSeconds = Math.max(1,
                        (long) Math.ceil(missing * windowSeconds / bucket.permits));
                allowed = false;
            } else {
                bucket.tokens -= 1.0;
                allowed = true;
            }
            remaining = Math.floor(bucket.tokens);
        }
        evictIdleBuckets(now);
        return new Decision(allowed, Math.max(0, (long) remaining), retryAfterSeconds);
    }

    /** Diagnostics for tests: tracked sliding-window keys. */
    public int trackedKeys() {
        return hits.size();
    }

    /** Diagnostics for tests: tracked token buckets. */
    int trackedBuckets() {
        return buckets.size();
    }

    private void evictExpiredHits(Instant now) {
        if (hits.size() <= maxKeys) {
            return;
        }
        for (Map.Entry<String, WindowLog> entry : hits.entrySet()) {
            WindowLog log = entry.getValue();
            synchronized (log) {
                Instant cutoff = now.minus(log.window);
                while (!log.events.isEmpty() && !log.events.peekFirst().isAfter(cutoff)) {
                    log.events.removeFirst();
                }
                if (log.events.isEmpty()) {
                    hits.remove(entry.getKey(), log);
                }
            }
        }
    }

    private void evictIdleBuckets(Instant now) {
        if (buckets.size() <= maxKeys) {
            return;
        }
        buckets.entrySet().removeIf(entry -> {
            TokenBucket bucket = entry.getValue();
            synchronized (bucket) {
                return bucket.updatedAt.isBefore(now.minus(bucket.window));
            }
        });
    }

    private static final class WindowLog {
        private final Duration window;
        private final Deque<Instant> events = new ArrayDeque<>();

        private WindowLog(Duration window) {
            this.window = window;
        }
    }

    private static final class TokenBucket {
        private final int permits;
        private final Duration window;
        private double tokens;
        private Instant updatedAt;

        private TokenBucket(int permits, Duration window, Instant now) {
            this.permits = permits;
            this.window = window;
            this.tokens = permits;
            this.updatedAt = now;
        }
    }
}
