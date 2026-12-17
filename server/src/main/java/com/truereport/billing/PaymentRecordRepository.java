package com.truereport.billing;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.UUID;

public interface PaymentRecordRepository extends JpaRepository<PaymentRecord, UUID> {

    List<PaymentRecord> findByInvoiceIdOrderByRecordedAtAsc(UUID invoiceId);

    /** Cumulative paid amount (§G.9: PAID when this reaches the invoice total). */
    @Query("select coalesce(sum(p.amountMinor), 0) from PaymentRecord p"
            + " where p.invoiceId = :invoiceId")
    long sumByInvoiceId(@Param("invoiceId") UUID invoiceId);

    boolean existsByInvoiceId(UUID invoiceId);
}
