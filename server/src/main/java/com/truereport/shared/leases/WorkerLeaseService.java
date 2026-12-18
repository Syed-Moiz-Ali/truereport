package com.truereport.shared.leases;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataAccessException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.UUID;
import java.util.function.Supplier;

/**
 * M6-05 (B-G6): per-worker lease so two API instances never run the same
 * {@code @Scheduled} worker tick at once (M6-scale-ops §E/§G.3). Each worker
 * names its unit ("delivery", "dunning", ...), tries to acquire the lease at
 * tick start and releases it in a {@code finally}; a tick that cannot acquire
 * skips - with one instance the lease is always acquired, so behaviour is
 * unchanged.
 *
 * <p>The holder is a random instance UUID generated once per JVM. Acquisition
 * is one conditional UPDATE ({@link WorkerLeaseRepository#claim}), so the
 * database row lock makes concurrent acquisition atomic: exactly one instance
 * wins, and an expired lease (crashed holder) is stolen by the next tick. The
 * TTL ({@code truereport.leases.ttl-ms}, default 10 minutes) bounds how long a
 * dead instance blocks the others; a tick longer than the TTL can overlap
 * another instance, which the workers' at-least-once, idempotent handlers
 * tolerate (exactly-once is not the contract).
 *
 * <p>Every lease statement runs in its own {@code REQUIRES_NEW} transaction:
 * workers that are themselves transactional (e.g. {@code RetentionService})
 * must not hold the lease row lock until their long transaction commits.
 *
 * <p>Clock-injectable: tests pass a fixed/mutable {@link Clock} and read the
 * stored window back.
 */
@Service
public class WorkerLeaseService {

    private static final Logger LOG = LoggerFactory.getLogger(WorkerLeaseService.class);

    private final WorkerLeaseRepository leases;
    private final TransactionTemplate ownTransaction;
    private final Clock clock;
    private final Duration ttl;
    private final String holderId;

    public WorkerLeaseService(WorkerLeaseRepository leases,
                              PlatformTransactionManager transactionManager,
                              Clock clock,
                              @Value("${truereport.leases.ttl-ms:600000}") long ttlMs) {
        this.leases = leases;
        this.ownTransaction = new TransactionTemplate(transactionManager);
        this.ownTransaction.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        this.clock = clock;
        this.ttl = Duration.ofMillis(ttlMs);
        this.holderId = UUID.randomUUID().toString();
    }

    /** This JVM's holder id (a random UUID, one per instance). */
    public String holderId() {
        return holderId;
    }

    /** Acquires (or renews our own) lease with the configured TTL. */
    public boolean tryAcquire(String leaseName) {
        return tryAcquire(leaseName, ttl);
    }

    /**
     * Acquires the lease when it is free, expired or already ours; returns
     * false while another live holder owns it.
     */
    public boolean tryAcquire(String leaseName, Duration ttl) {
        LocalDateTime now = LocalDateTime.now(clock);
        LocalDateTime expiresAt = now.plus(ttl);
        // null = no row yet (first tick ever on a fresh schema)
        Boolean acquired = inOwnTransaction(() -> {
            if (leases.claim(leaseName, holderId, now, expiresAt) > 0) {
                return Boolean.TRUE;
            }
            return leases.existsById(leaseName) ? Boolean.FALSE : null;
        });
        if (acquired != null) {
            if (acquired) {
                LOG.debug("Worker lease {} acquired by {}", leaseName, holderId);
            } else {
                LOG.debug("Worker lease {} held by another instance, skipping tick", leaseName);
            }
            return acquired;
        }
        try {
            inOwnTransaction(() -> {
                leases.saveAndFlush(new WorkerLease(leaseName, holderId, now, expiresAt));
                return Boolean.TRUE;
            });
            LOG.debug("Worker lease {} created by {}", leaseName, holderId);
            return true;
        } catch (DataAccessException concurrentInsert) {
            // Another instance created the row between our claim and insert
            // (duplicate key), or we lost an insert deadlock: the claim in a
            // fresh transaction sees the committed row and decides by expiry.
            return inOwnTransaction(() -> leases.claim(leaseName, holderId, now, expiresAt) > 0);
        }
    }

    /** Extends only a lease this instance still owns; false after a takeover. */
    public boolean renew(String leaseName) {
        return renew(leaseName, ttl);
    }

    public boolean renew(String leaseName, Duration ttl) {
        LocalDateTime now = LocalDateTime.now(clock);
        return Boolean.TRUE.equals(inOwnTransaction(() ->
                leases.renew(leaseName, holderId, now, now.plus(ttl)) > 0));
    }

    /** Frees the lease for any instance; false when we no longer hold it. */
    public boolean release(String leaseName) {
        LocalDateTime now = LocalDateTime.now(clock);
        return Boolean.TRUE.equals(inOwnTransaction(() ->
                leases.release(leaseName, holderId, now) > 0));
    }

    private <T> T inOwnTransaction(Supplier<T> work) {
        return ownTransaction.execute(status -> work.get());
    }
}
