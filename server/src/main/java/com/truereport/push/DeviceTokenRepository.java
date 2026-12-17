package com.truereport.push;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * M5-07: device token rows. Delivery selects a user's ACTIVE tokens; the
 * UNIQUE (user_id, platform, token_hash) key drives registration upsert.
 */
public interface DeviceTokenRepository extends JpaRepository<DeviceToken, UUID> {

    Optional<DeviceToken> findByUserIdAndPlatformAndTokenHash(UUID userId, String platform,
                                                              byte[] tokenHash);

    List<DeviceToken> findByUserIdAndActiveTrueOrderByCreatedAtAsc(UUID userId);

    List<DeviceToken> findByTokenHashAndActiveTrue(byte[] tokenHash);

    Optional<DeviceToken> findByIdAndUserId(UUID id, UUID userId);
}
