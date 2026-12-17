package com.truereport.webhook;

import java.time.Duration;

/**
 * M5-04 delivery retry policy (M5-enterprise §E/§G): exponential-ish backoff
 * 1m, 5m, 30m, 2h, 8h, then 24h per further attempt; dead-letter once the
 * configured attempt budget (default 8) is exhausted.
 *
 * <p>Retryable = transport errors, 5xx, 408 and 429. Every other 4xx is the
 * receiver rejecting the request itself (bad URL, moved endpoint, auth), so
 * retrying it for two days would only spam them - those end FAILED.
 */
public final class WebhookRetryPolicy {

    private static final Duration[] BACKOFF = {
            Duration.ofMinutes(1),
            Duration.ofMinutes(5),
            Duration.ofMinutes(30),
            Duration.ofHours(2),
            Duration.ofHours(8),
            Duration.ofHours(24),
    };

    private WebhookRetryPolicy() {
    }

    /** Delay after the given (1-based) failed attempt. */
    public static Duration delayAfter(int attempt) {
        int index = Math.min(Math.max(attempt, 1), BACKOFF.length) - 1;
        return BACKOFF[index];
    }

    /** A response status that deserves another attempt. */
    public static boolean retryable(int status) {
        return status == 408 || status == 429 || status >= 500;
    }
}
