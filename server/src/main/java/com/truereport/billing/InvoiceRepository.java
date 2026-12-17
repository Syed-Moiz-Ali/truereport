package com.truereport.billing;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface InvoiceRepository extends JpaRepository<Invoice, UUID> {

    Page<Invoice> findByOrganisationIdOrderByCreatedAtDesc(UUID organisationId,
                                                           Pageable pageable);

    Page<Invoice> findAllByOrderByCreatedAtDesc(Pageable pageable);

    /** M3-04 reactivation: an unsettled issued invoice keeps the subscription in grace/suspension. */
    boolean existsBySubscriptionIdAndStatus(UUID subscriptionId, InvoiceStatus status);
}
