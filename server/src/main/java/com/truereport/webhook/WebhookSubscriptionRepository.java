package com.truereport.webhook;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** M5-04 webhook subscription access; every read is organisation-scoped. */
public interface WebhookSubscriptionRepository extends JpaRepository<WebhookSubscription, UUID> {

    List<WebhookSubscription> findByOrganisationIdOrderByCreatedAtDesc(UUID organisationId);

    List<WebhookSubscription> findByOrganisationIdAndActiveTrueOrderByCreatedAtAsc(
            UUID organisationId);

    Optional<WebhookSubscription> findByIdAndOrganisationId(UUID id, UUID organisationId);
}
