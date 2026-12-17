package com.truereport.billing;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface InvoiceLineRepository extends JpaRepository<InvoiceLine, UUID> {

    /** Ids are UUIDv7, so id order is creation order (lines have no audit cols). */
    List<InvoiceLine> findByInvoiceIdOrderByIdAsc(UUID invoiceId);
}
