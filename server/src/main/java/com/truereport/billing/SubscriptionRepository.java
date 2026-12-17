package com.truereport.billing;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface SubscriptionRepository extends JpaRepository<Subscription, UUID> {

    Optional<Subscription> findByOrganisationId(UUID organisationId);

    boolean existsByOrganisationId(UUID organisationId);
}
