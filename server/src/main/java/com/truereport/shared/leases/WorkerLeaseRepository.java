package com.truereport.shared.leases;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;

/**
 * M6-05 worker lease access (V185). Every state change is one conditional
 * UPDATE so MySQL's row lock decides the winner between instances:
 *
 * <ul>
 *   <li>{@link #claim} takes a free, expired or already-owned lease - the
 *       {@code expires_at <= now OR holder_id = me} predicate is both the
 *       steal of a crashed holder's lease and the renewal of our own;</li>
 *   <li>{@link #renew} extends only a lease this holder still owns;</li>
 *   <li>{@link #release} expires the row in place (kept for diagnostics), so
 *       the next claim - from any instance - takes it immediately.</li>
 * </ul>
 *
 * All comparisons use the caller's {@code now} (the injected Clock), never the
 * database clock, so tests are deterministic; instances are expected to be
 * NTP-synced.
 */
public interface WorkerLeaseRepository extends JpaRepository<WorkerLease, String> {

    @Modifying
    @Query("update WorkerLease l set l.holderId = :holderId, l.acquiredAt = :now,"
            + " l.expiresAt = :expiresAt, l.heartbeatAt = :now, l.version = l.version + 1"
            + " where l.leaseName = :leaseName"
            + " and (l.expiresAt <= :now or l.holderId = :holderId)")
    int claim(@Param("leaseName") String leaseName, @Param("holderId") String holderId,
              @Param("now") LocalDateTime now, @Param("expiresAt") LocalDateTime expiresAt);

    @Modifying
    @Query("update WorkerLease l set l.expiresAt = :expiresAt, l.heartbeatAt = :now,"
            + " l.version = l.version + 1"
            + " where l.leaseName = :leaseName and l.holderId = :holderId")
    int renew(@Param("leaseName") String leaseName, @Param("holderId") String holderId,
              @Param("now") LocalDateTime now, @Param("expiresAt") LocalDateTime expiresAt);

    @Modifying
    @Query("update WorkerLease l set l.expiresAt = :now, l.heartbeatAt = :now,"
            + " l.version = l.version + 1"
            + " where l.leaseName = :leaseName and l.holderId = :holderId")
    int release(@Param("leaseName") String leaseName, @Param("holderId") String holderId,
                @Param("now") LocalDateTime now);
}
