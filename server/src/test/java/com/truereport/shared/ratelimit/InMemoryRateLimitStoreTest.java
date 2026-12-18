package com.truereport.shared.ratelimit;

import org.junit.jupiter.api.Test;

import java.time.Duration;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-06: the in-memory default store against the shared contract, plus the
 * behaviour only it has - exact token-bucket refill inside the window and the
 * 10k-key bounded eviction of both maps.
 */
class InMemoryRateLimitStoreTest extends RateLimitStoreContract {

    private final InMemoryRateLimitStore store = new InMemoryRateLimitStore(clock);

    @Override
    protected RateLimitStore store() {
        return store;
    }

    @Test
    void tokenBucketRefillsContinuouslyNotOnlyAtTheWindowBoundary() {
        InMemoryRateLimitStore store = new InMemoryRateLimitStore(clock);
        String key = "refill-" + UUID.randomUUID();
        assertTrue(store.acquire(key, 2, WINDOW).allowed());
        assertTrue(store.acquire(key, 2, WINDOW).allowed());
        assertFalse(store.acquire(key, 2, WINDOW).allowed());

        // 2 permits per minute = one token back after 30s (the M5-02 test).
        clock.advance(Duration.ofSeconds(30));
        assertTrue(store.acquire(key, 2, WINDOW).allowed());
        assertFalse(store.acquire(key, 2, WINDOW).allowed());
    }

    @Test
    void evictsExpiredWindowKeysOnceTheMapExceedsItsBound() {
        InMemoryRateLimitStore store = new InMemoryRateLimitStore(clock, 100);
        for (int i = 0; i < 500; i++) {
            store.hit("evict-" + i, WINDOW, 5);
        }
        clock.advance(WINDOW.plusSeconds(1));
        store.hit("evict-after", WINDOW, 5);
        assertTrue(store.trackedKeys() <= 100, "map must stay bounded, was " + store.trackedKeys());
    }

    @Test
    void evictsIdleTokenBucketsOnceTheMapExceedsItsBound() {
        InMemoryRateLimitStore store = new InMemoryRateLimitStore(clock, 100);
        for (int i = 0; i < 500; i++) {
            store.acquire("bucket-" + i, 5, WINDOW);
        }
        clock.advance(WINDOW.plusSeconds(1));
        store.acquire("bucket-after", 5, WINDOW);
        assertTrue(store.trackedBuckets() <= 100,
                "map must stay bounded, was " + store.trackedBuckets());
    }
}
