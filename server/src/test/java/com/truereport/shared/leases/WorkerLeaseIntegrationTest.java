package com.truereport.shared.leases;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.PlatformTransactionManager;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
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
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-05 worker leases against the real schema (V185) with a mutable clock:
 * one instance acquires and release hands over, a second instance is excluded
 * while the lease is live, an expired lease is stolen, renew extends only for
 * the holder, and two threads acquiring concurrently produce exactly one
 * winner (the conditional UPDATE is atomic in MySQL).
 *
 * <p>Lease names are unique per test, so the rows never collide with the
 * schedulers running in this or any other context on the shared database.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class WorkerLeaseIntegrationTest {

    private static final Duration TTL = Duration.ofMinutes(10);

    @Autowired
    private WorkerLeaseRepository leaseRows;
    @Autowired
    private PlatformTransactionManager transactionManager;
    @Autowired
    private JdbcTemplate jdbc;

    private final List<String> leaseNames = new ArrayList<>();
    private MutableClock clock;

    @BeforeEach
    void setUp() {
        clock = new MutableClock(Instant.parse("2026-01-01T00:00:00Z"));
    }

    @AfterEach
    void cleanup() {
        for (String leaseName : leaseNames) {
            jdbc.update("DELETE FROM worker_leases WHERE lease_name = ?", leaseName);
        }
        leaseNames.clear();
    }

    /** A service instance is one JVM: every call gets its own random holder. */
    private WorkerLeaseService instance() {
        return new WorkerLeaseService(leaseRows, transactionManager, clock, TTL.toMillis());
    }

    private String newLeaseName() {
        String leaseName = "test-lease-" + UUID.randomUUID();
        leaseNames.add(leaseName);
        return leaseName;
    }

    private String holder(String leaseName) {
        return jdbc.queryForObject("SELECT holder_id FROM worker_leases WHERE lease_name = ?",
                String.class, leaseName);
    }

    private LocalDateTime expiresAt(String leaseName) {
        return jdbc.queryForObject("SELECT expires_at FROM worker_leases WHERE lease_name = ?",
                LocalDateTime.class, leaseName);
    }

    @Test
    void oneInstanceAcquiresAndReleaseHandsTheLeaseOver() {
        WorkerLeaseService first = instance();
        WorkerLeaseService second = instance();
        String leaseName = newLeaseName();

        assertTrue(first.tryAcquire(leaseName));
        assertEquals(first.holderId(), holder(leaseName));

        assertTrue(first.release(leaseName));
        // Same frozen instant: a released row is expired at now, so the next
        // claim (from any instance) wins immediately.
        assertTrue(second.tryAcquire(leaseName));
        assertEquals(second.holderId(), holder(leaseName));
    }

    @Test
    void aSecondInstanceIsExcludedWhileTheLeaseIsLive() {
        WorkerLeaseService first = instance();
        WorkerLeaseService second = instance();
        String leaseName = newLeaseName();

        assertTrue(first.tryAcquire(leaseName));
        assertFalse(second.tryAcquire(leaseName));
        assertFalse(second.release(leaseName), "release is holder-only");
        assertEquals(first.holderId(), holder(leaseName));

        assertTrue(first.tryAcquire(leaseName), "the holder re-enters its own lease");
        assertFalse(second.tryAcquire(leaseName));
    }

    @Test
    void anExpiredLeaseIsStolenByTheNextInstance() {
        WorkerLeaseService first = instance();
        WorkerLeaseService second = instance();
        String leaseName = newLeaseName();

        assertTrue(first.tryAcquire(leaseName));
        clock.advance(TTL.minusSeconds(1));
        assertFalse(second.tryAcquire(leaseName), "still inside the TTL");
        clock.advance(Duration.ofSeconds(2));
        assertTrue(second.tryAcquire(leaseName), "expired lease is takeable");
        assertEquals(second.holderId(), holder(leaseName));
    }

    @Test
    void renewExtendsOnlyForTheHolder() {
        WorkerLeaseService first = instance();
        WorkerLeaseService second = instance();
        String leaseName = newLeaseName();

        assertTrue(first.tryAcquire(leaseName));
        LocalDateTime originalExpiry = expiresAt(leaseName);

        clock.advance(Duration.ofMinutes(9));
        assertTrue(first.renew(leaseName));
        assertTrue(expiresAt(leaseName).isAfter(originalExpiry));
        assertFalse(second.renew(leaseName), "a non-holder cannot renew");

        clock.advance(Duration.ofMinutes(2)); // 11m after acquire, 2m after renew
        assertFalse(second.tryAcquire(leaseName), "renew extended the window");
        clock.advance(Duration.ofMinutes(9)); // 20m after acquire, 11m after renew
        assertTrue(second.tryAcquire(leaseName));
        assertEquals(second.holderId(), holder(leaseName));
    }

    @Test
    void concurrentAcquisitionLetsExactlyOneInstanceWin() throws Exception {
        WorkerLeaseService first = instance();
        WorkerLeaseService second = instance();
        assertNotEquals(first.holderId(), second.holderId());
        String leaseName = newLeaseName();
        CyclicBarrier start = new CyclicBarrier(2);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<Boolean> firstAttempt = pool.submit(() -> {
                start.await(30, TimeUnit.SECONDS);
                return first.tryAcquire(leaseName);
            });
            Future<Boolean> secondAttempt = pool.submit(() -> {
                start.await(30, TimeUnit.SECONDS);
                return second.tryAcquire(leaseName);
            });
            boolean firstWon = firstAttempt.get(60, TimeUnit.SECONDS);
            boolean secondWon = secondAttempt.get(60, TimeUnit.SECONDS);

            assertTrue(firstWon ^ secondWon, "exactly one instance acquires");
            assertEquals(firstWon ? first.holderId() : second.holderId(), holder(leaseName));
        } finally {
            pool.shutdownNow();
        }
    }

    /** Fixed zone, settable instant: the lease service reads only the clock. */
    private static final class MutableClock extends Clock {

        private volatile Instant instant;

        MutableClock(Instant start) {
            this.instant = start;
        }

        void advance(Duration duration) {
            instant = instant.plus(duration);
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            throw new UnsupportedOperationException("test clock is UTC");
        }

        @Override
        public Instant instant() {
            return instant;
        }
    }
}
