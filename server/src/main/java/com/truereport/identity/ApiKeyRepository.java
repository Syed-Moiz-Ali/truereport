package com.truereport.identity;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * M5-02: API key rows. Lookup during authentication goes through the UNIQUE
 * {@code key_hash} index - the raw key never reaches a query.
 */
public interface ApiKeyRepository extends JpaRepository<ApiKey, UUID> {

    Optional<ApiKey> findByKeyHash(byte[] keyHash);

    List<ApiKey> findByOrganisationIdOrderByCreatedAtDesc(UUID organisationId);

    Optional<ApiKey> findByIdAndOrganisationId(UUID id, UUID organisationId);
}
