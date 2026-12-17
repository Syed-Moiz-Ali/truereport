package com.truereport.delivery.whatsapp;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * M5-06: in-memory token bucket per WhatsApp recipient (M5-enterprise §J abuse
 * limits), mirroring the M5-05 SMS limiter. The delivery service already
 * limits one workshop to {@code DELIVERY_RATE_LIMIT_PER_HOUR} sends per
 * recipient; this limiter is the platform-wide guard so the same number cannot
 * be messaged from many branches. Capacity/refill are
 * {@code WHATSAPP_RATE_PER_RECIPIENT_PER_HOUR} (default 20). State is per JVM
 * instance (M6 externalises it) and idle buckets are evicted so the map stays
 * bounded.
 */
public class WhatsAppRecipientLimiter {

    static final int MAX_TRACKED_RECIPIENTS = 10_000;
    private static final Duration EVICTION_AGE = Duration.ofHours(1);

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

    private final double permitsPerHour;
    private final Clock clock;
    private final Map<String, Bucket> buckets = new ConcurrentHashMap<>();

    public WhatsAppRecipientLimiter(int permitsPerHour, Clock clock) {
        this.permitsPerHour = Math.max(1, permitsPerHour);
        this.clock = clock;
    }

    public Decision acquire(String recipient) {
        Instant now = clock.instant();
        Bucket bucket = buckets.computeIfAbsent(recipient,
                ignored -> new Bucket(permitsPerHour, now));
        synchronized (bucket) {
            double elapsedSeconds = Math.max(0,
                    Duration.between(bucket.updatedAt, now).toMillis() / 1000.0);
            bucket.tokens = Math.min(permitsPerHour,
                    bucket.tokens + elapsedSeconds * permitsPerHour / 3600.0);
            bucket.updatedAt = now;
            if (bucket.tokens < 1.0) {
                double missing = 1.0 - bucket.tokens;
                long retryAfter = (long) Math.ceil(missing * 3600.0 / permitsPerHour);
                return new Decision(false, Math.max(1, retryAfter));
            }
            bucket.tokens -= 1.0;
        }
        evictIdle(now);
        return new Decision(true, 0);
    }

    private void evictIdle(Instant now) {
        if (buckets.size() <= MAX_TRACKED_RECIPIENTS) {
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
