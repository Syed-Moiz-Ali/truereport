package com.truereport.push;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * M5-07: in-memory sliding one-minute window per user in front of the push
 * fan-out - one noisy event loop can never hammer a device (and the FCM quota)
 * many times a second. Process-local by design (a multi-instance deployment
 * gets the per-instance budget; externalising is M6 work, like every other
 * in-memory limiter in this codebase). {@code perMinute <= 0} disables it.
 */
class PushRateLimiter {

    private static final int MAX_TRACKED_USERS = 10_000;
    private static final Duration WINDOW = Duration.ofMinutes(1);

    private final int perMinute;
    private final Clock clock;
    private final Map<UUID, Deque<Instant>> attempts = new ConcurrentHashMap<>();

    PushRateLimiter(int perMinute, Clock clock) {
        this.perMinute = perMinute;
        this.clock = clock;
    }

    boolean allows(UUID userId) {
        if (perMinute <= 0 || userId == null) {
            return true;
        }
        Instant now = clock.instant();
        Deque<Instant> window = attempts.computeIfAbsent(userId, key -> new ArrayDeque<>());
        synchronized (window) {
            Instant cutoff = now.minus(WINDOW);
            while (!window.isEmpty() && !window.peekFirst().isAfter(cutoff)) {
                window.pollFirst();
            }
            if (window.size() >= perMinute) {
                return false;
            }
            window.addLast(now);
        }
        prune(now);
        return true;
    }

    private void prune(Instant now) {
        if (attempts.size() <= MAX_TRACKED_USERS) {
            return;
        }
        Instant cutoff = now.minus(WINDOW);
        attempts.entrySet().removeIf(entry -> {
            Deque<Instant> window = entry.getValue();
            synchronized (window) {
                return window.isEmpty() || !window.peekLast().isAfter(cutoff);
            }
        });
    }
}
