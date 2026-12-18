package com.truereport.shared.ratelimit;

import java.time.Duration;

/**
 * M6-06: the seam every in-memory limiter in the server goes through, so a
 * second API instance can share the counters ({@code RATE_LIMIT_STORE=jdbc})
 * without any limiter changing again.
 *
 * <p>Two operations cover the two algorithms the limiters use:
 * <ul>
 *   <li>{@link #hit} - sliding-window event log: at most {@code limit} events
 *       per key in any {@code window} (auth filter, public report filter,
 *       push, technician job create).</li>
 *   <li>{@link #acquire} - token bucket: {@code permits} capacity refilling
 *       evenly over {@code window} (API key, SMS and WhatsApp recipients).</li>
 * </ul>
 *
 * <p>The in-memory implementation keeps today's exact per-instance semantics
 * (including the bounded 10k-key eviction). The JDBC implementation is a
 * fixed-window counter shared through the {@code rate_limit_buckets} table
 * (V186): it is meant for a multi-instance deployment and is NOT enabled by
 * default - a single instance keeps {@code RATE_LIMIT_STORE=memory}. In JDBC
 * mode both operations share one counter per (key, window), the standard
 * fixed-window trade-off: a burst can straddle a window boundary, so it is
 * marginally more permissive than the in-memory algorithms. Limits, key
 * spaces and error responses are unchanged either way.
 */
public interface RateLimitStore {

    /**
     * Records one event for {@code key} and decides whether it fits.
     *
     * @return allowed with the remaining budget, or denied with the seconds
     *         until the oldest event leaves the window
     */
    Decision hit(String key, Duration window, int limit);

    /** Consumes one permit from a token bucket refilling over {@code window}. */
    Decision acquire(String key, int permits, Duration window);

    /** One decision: allowed, remaining budget and seconds until retry. */
    record Decision(boolean allowed, long remaining, long retryAfterSeconds) {
    }
}
