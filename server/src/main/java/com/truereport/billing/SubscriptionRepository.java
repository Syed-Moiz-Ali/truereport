package com.truereport.billing;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface SubscriptionRepository extends JpaRepository<Subscription, UUID> {

    Optional<Subscription> findByOrganisationId(UUID organisationId);

    boolean existsByOrganisationId(UUID organisationId);

    /** M3-04 sweep: deadline-checked rows only (CANCELLED is terminal, never selected). */
    java.util.List<Subscription> findByStatus(SubscriptionStatus status);
}
