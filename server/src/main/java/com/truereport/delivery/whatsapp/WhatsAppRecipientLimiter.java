package com.truereport.delivery.whatsapp;

import com.truereport.shared.ratelimit.RateLimitStore;

import java.time.Duration;

/**
 * M5-06: per-recipient abuse limit for WhatsApp (M5-enterprise §J), mirroring
 * the M5-05 SMS limiter. Capacity/refill are
 * {@code WHATSAPP_RATE_PER_RECIPIENT_PER_HOUR} (default 20); M6-06 moved the
 * bucket into the shared {@link RateLimitStore} (key {@code whatsapp:<e164>}),
 * per instance by default and shareable with {@code RATE_LIMIT_STORE=jdbc}.
 */
public class WhatsAppRecipientLimiter {

    private static final Duration WINDOW = Duration.ofHours(1);

    public record Decision(boolean allowed, long retryAfterSeconds) {
    }

    private final int permitsPerHour;
    private final RateLimitStore rateLimitStore;

    public WhatsAppRecipientLimiter(int permitsPerHour, RateLimitStore rateLimitStore) {
        this.permitsPerHour = Math.max(1, permitsPerHour);
        this.rateLimitStore = rateLimitStore;
    }

    public Decision acquire(String recipient) {
        RateLimitStore.Decision decision = rateLimitStore.acquire(
                "whatsapp:" + recipient, permitsPerHour, WINDOW);
        return new Decision(decision.allowed(), decision.retryAfterSeconds());
    }
}
