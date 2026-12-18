package com.truereport.identity;

import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** M7-01: signup verification rows (token lookups, live-per-email, retention). */
public interface SignupVerificationRepository extends JpaRepository<SignupVerification, UUID> {

    Optional<SignupVerification> findByTokenHash(byte[] tokenHash);

    List<SignupVerification> findByEmailNormalizedAndConsumedAtIsNull(String emailNormalized);

    int deleteByExpiresAtBefore(LocalDateTime cutoff);
}
