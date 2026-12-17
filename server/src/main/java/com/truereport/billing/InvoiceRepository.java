package com.truereport.billing;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface InvoiceRepository extends JpaRepository<Invoice, UUID> {

    Page<Invoice> findByOrganisationIdOrderByCreatedAtDesc(UUID organisationId,
                                                           Pageable pageable);

    Page<Invoice> findAllByOrderByCreatedAtDesc(Pageable pageable);

    /** M3-08 gateway webhook: the provider event names the issued invoice number. */
    Optional<Invoice> findByNumber(String number);

    /** M3-04 reactivation: an unsettled issued invoice keeps the subscription in grace/suspension. */
    boolean existsBySubscriptionIdAndStatus(UUID subscriptionId, InvoiceStatus status);

    /** M3-05 dunning: only ISSUED invoices can be past due (PAID/VOID are terminal). */
    List<Invoice> findByStatus(InvoiceStatus status);

    /**
     * M3-05 rollover: the per-period duplicate guard. V175 has no unique index
     * on (organisation, period), so the scheduler checks before minting.
     */
    boolean existsByOrganisationIdAndPeriodStartAndPeriodEnd(UUID organisationId,
                                                             LocalDate periodStart,
                                                             LocalDate periodEnd);
}
