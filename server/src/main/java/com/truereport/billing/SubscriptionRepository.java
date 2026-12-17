package com.truereport.billing;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SubscriptionRepository extends JpaRepository<Subscription, UUID> {

    Optional<Subscription> findByOrganisationId(UUID organisationId);

    boolean existsByOrganisationId(UUID organisationId);

    /** M3-04 sweep: deadline-checked rows only (CANCELLED is terminal, never selected). */
    List<Subscription> findByStatus(SubscriptionStatus status);

    /** M3-07 console: paged directory, newest organisations first. */
    Page<Subscription> findAllByOrderByCreatedAtDesc(Pageable pageable);

    /** M3-07 console: paged directory filtered by lifecycle status. */
    Page<Subscription> findByStatusOrderByCreatedAtDesc(SubscriptionStatus status,
                                                       Pageable pageable);

    /** M3-05 rollover: ACTIVE rows whose paid period ended at or before now. */
    List<Subscription> findByStatusAndCurrentPeriodEndLessThanEqual(SubscriptionStatus status,
                                                                   LocalDateTime now);
}
