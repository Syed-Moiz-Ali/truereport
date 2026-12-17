package com.truereport.identity.sso;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

/**
 * M5-09: state rows are consumed with one atomic UPDATE (single-use even
 * under concurrent callbacks) and pruned opportunistically - no scheduler.
 */
public interface SsoLoginStateRepository extends JpaRepository<SsoLoginState, UUID> {

    Optional<SsoLoginState> findByStateHash(byte[] stateHash);

    /** Returns 1 for the single winner; 0 for unknown, expired, or replayed state. */
    @Modifying
    @Transactional
    @Query("""
            update SsoLoginState s set s.consumedAt = :now
            where s.stateHash = :hash and s.consumedAt is null and s.expiresAt > :now
            """)
    int consume(@Param("hash") byte[] stateHash, @Param("now") LocalDateTime now);

    @Modifying
    @Transactional
    @Query("delete from SsoLoginState s where s.expiresAt < :cutoff")
    int deleteExpired(@Param("cutoff") LocalDateTime cutoff);
}
