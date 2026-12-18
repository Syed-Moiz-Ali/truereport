package com.truereport.shared.leases;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.transaction.PlatformTransactionManager;

import java.time.Clock;
import java.time.Duration;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * M6-05: the lease service's decision logic with a fixed clock and a mocked
 * repository - a free lease is created for this instance, another live holder
 * skips the tick, the conditional claim owns steal/renew, an insert race falls
 * back to the claim, renew/release only act for the holder, and the holder is
 * a per-instance UUID.
 */
class WorkerLeaseServiceTest {

    private static final LocalDateTime NOW = LocalDateTime.of(2026, 12, 18, 9, 0);
    private static final Clock CLOCK =
            Clock.fixed(NOW.toInstant(ZoneOffset.UTC), ZoneOffset.UTC);
    private static final Duration TTL = Duration.ofMinutes(10);
    private static final String LEASE = "delivery";

    private WorkerLeaseRepository leases;
    private WorkerLeaseService service;

    @BeforeEach
    void setUp() {
        leases = mock(WorkerLeaseRepository.class);
        service = new WorkerLeaseService(leases, mock(PlatformTransactionManager.class),
                CLOCK, TTL.toMillis());
    }

    @Test
    void aFreeLeaseIsCreatedForThisInstance() {
        when(leases.claim(LEASE, service.holderId(), NOW, NOW.plus(TTL))).thenReturn(0);
        when(leases.existsById(LEASE)).thenReturn(false);

        assertTrue(service.tryAcquire(LEASE));

        ArgumentCaptor<WorkerLease> created = ArgumentCaptor.forClass(WorkerLease.class);
        verify(leases).saveAndFlush(created.capture());
        assertEquals(LEASE, created.getValue().getLeaseName());
        assertEquals(service.holderId(), created.getValue().getHolderId());
        assertEquals(NOW, created.getValue().getAcquiredAt());
        assertEquals(NOW.plus(TTL), created.getValue().getExpiresAt());
        assertEquals(NOW, created.getValue().getHeartbeatAt());
        assertEquals(0, created.getValue().getVersion());
    }

    @Test
    void aLeaseHeldByAnotherInstanceSkipsTheTick() {
        when(leases.claim(LEASE, service.holderId(), NOW, NOW.plus(TTL))).thenReturn(0);
        when(leases.existsById(LEASE)).thenReturn(true);

        assertFalse(service.tryAcquire(LEASE));

        verify(leases, never()).saveAndFlush(any());
    }

    @Test
    void anExpiredOrOwnedLeaseIsWonByTheConditionalClaim() {
        // The repository predicate (expires_at <= now OR holder = me) is the
        // single arbiter; the service trusts a one-row update as acquisition.
        when(leases.claim(LEASE, service.holderId(), NOW, NOW.plus(TTL))).thenReturn(1);

        assertTrue(service.tryAcquire(LEASE));

        verify(leases, never()).existsById(anyString());
        verify(leases, never()).saveAndFlush(any());
    }

    @Test
    void aConcurrentInsertFallsBackToTheClaim() {
        when(leases.claim(LEASE, service.holderId(), NOW, NOW.plus(TTL))).thenReturn(0, 1);
        when(leases.existsById(LEASE)).thenReturn(false);
        when(leases.saveAndFlush(any())).thenThrow(
                new DataIntegrityViolationException("duplicate lease name"));

        assertTrue(service.tryAcquire(LEASE), "the winner's row was already expired");
    }

    @Test
    void aConcurrentInsertWithoutTakeoverIsNotAcquired() {
        when(leases.claim(LEASE, service.holderId(), NOW, NOW.plus(TTL))).thenReturn(0);
        when(leases.existsById(LEASE)).thenReturn(false);
        when(leases.saveAndFlush(any())).thenThrow(
                new DataIntegrityViolationException("duplicate lease name"));

        assertFalse(service.tryAcquire(LEASE));
    }

    @Test
    void renewExtendsOnlyWhileWeHoldTheLease() {
        when(leases.renew(LEASE, service.holderId(), NOW, NOW.plus(TTL))).thenReturn(1, 0);

        assertTrue(service.renew(LEASE));
        assertFalse(service.renew(LEASE));
    }

    @Test
    void releaseFreesOnlyWhileWeHoldTheLease() {
        when(leases.release(LEASE, service.holderId(), NOW)).thenReturn(1, 0);

        assertTrue(service.release(LEASE));
        assertFalse(service.release(LEASE));
    }

    @Test
    void theDefaultAcquireUsesTheConfiguredTtl() {
        when(leases.claim(LEASE, service.holderId(), NOW, NOW.plus(TTL))).thenReturn(1);

        assertTrue(service.tryAcquire(LEASE));
    }

    @Test
    void eachServiceInstanceIsItsOwnHolder() {
        WorkerLeaseService other = new WorkerLeaseService(leases,
                mock(PlatformTransactionManager.class), CLOCK, TTL.toMillis());

        assertNotEquals(service.holderId(), other.holderId());
        assertEquals(service.holderId(), UUID.fromString(service.holderId()).toString());
    }
}
