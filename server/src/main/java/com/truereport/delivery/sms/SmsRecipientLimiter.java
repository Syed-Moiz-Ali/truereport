package com.truereport.delivery.sms;

import com.truereport.shared.ratelimit.RateLimitStore;

import java.time.Duration;

/**
 * M5-05: per-recipient abuse limit for SMS (M5-enterprise §J). The delivery
 * service already limits one workshop to {@code DELIVERY_RATE_LIMIT_PER_HOUR}
 * sends per recipient; this limiter is the platform-wide guard so the same
 * number cannot be texted from many branches. Capacity/refill are
 * {@code SMS_RATE_PER_RECIPIENT_PER_HOUR} (default 20); M6-06 moved the bucket
 * into the shared {@link RateLimitStore} (key {@code sms:<e164>}), per instance
 * by default and shareable with {@code RATE_LIMIT_STORE=jdbc}.
 */
public class SmsRecipientLimiter {

    private static final Duration WINDOW = Duration.ofHours(1);

    public record Decision(boolean allowed, long retryAfterSeconds) {
    }

    private final int permitsPerHour;
    private final RateLimitStore rateLimitStore;

    public SmsRecipientLimiter(int permitsPerHour, RateLimitStore rateLimitStore) {
        this.permitsPerHour = Math.max(1, permitsPerHour);
        this.rateLimitStore = rateLimitStore;
    }

    public Decision acquire(String recipient) {
        RateLimitStore.Decision decision = rateLimitStore.acquire(
                "sms:" + recipient, permitsPerHour, WINDOW);
        return new Decision(decision.allowed(), decision.retryAfterSeconds());
    }
}
