package com.truereport.shared.ratelimit;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-06: the JDBC store against the real schema (V186) and the shared
 * contract, plus what only it has - instances share one counter, concurrent
 * connections never exceed the limit, and expired rows are cleaned up.
 *
 * <p>Keys are unique per run and deleted afterwards, so rows never collide
 * with anything else on the shared database.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class JdbcRateLimitStoreIntegrationTest extends RateLimitStoreContract {

    @Autowired
    private JdbcTemplate jdbc;

    private final String prefix = "test-m6-06-" + UUID.randomUUID() + "-";
    private JdbcRateLimitStore store;

    @BeforeEach
    void setUp() {
        store = new JdbcRateLimitStore(jdbc, clock);
    }

    @AfterEach
    void cleanup() {
        jdbc.update("DELETE FROM rate_limit_buckets WHERE bucket_key LIKE ?", prefix + "%");
    }

    @Override
    protected RateLimitStore store() {
        return store;
    }

    @Override
    protected String keyPrefix() {
        return prefix;
    }

    @Test
    void aSecondInstanceSharesTheSameCounter() {
        JdbcRateLimitStore secondInstance = new JdbcRateLimitStore(jdbc, clock);
        String key = key();

        assertTrue(store.hit(key, WINDOW, 1).allowed());
        assertFalse(secondInstance.hit(key, WINDOW, 1).allowed(),
                "the other instance sees the same row");
    }

    @Test
    void concurrentConnectionsAllowExactlyTheLimit() throws Exception {
        String key = key();
        int limit = 5;
        int threads = 2;
        int attemptsEach = 10;
        CyclicBarrier start = new CyclicBarrier(threads);
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        List<Future<Integer>> accepted = new ArrayList<>();
        try {
            for (int t = 0; t < threads; t++) {
                accepted.add(pool.submit(() -> {
                    start.await(30, TimeUnit.SECONDS);
                    int allowed = 0;
                    for (int i = 0; i < attemptsEach; i++) {
                        if (store.hit(key, WINDOW, limit).allowed()) {
                            allowed++;
                        }
                    }
                    return allowed;
                }));
            }
            int total = 0;
            for (Future<Integer> future : accepted) {
                total += future.get(60, TimeUnit.SECONDS);
            }
            assertEquals(limit, total, "exactly the limit passes across connections");
        } finally {
            pool.shutdownNow();
        }
    }

    @Test
    void cleanupDeletesExpiredRows() {
        String key = key();
        store.hit(key, WINDOW, 5);
        clock.advance(WINDOW.plusSeconds(1));

        assertTrue(store.cleanupExpired(clock.instant()) >= 1);
        assertEquals(0, jdbc.queryForObject(
                "SELECT COUNT(*) FROM rate_limit_buckets WHERE bucket_key = ?",
                Integer.class, key));
    }
}
