package com.truereport.billing;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface InvoiceRepository extends JpaRepository<Invoice, UUID> {

    Page<Invoice> findByOrganisationIdOrderByCreatedAtDesc(UUID organisationId,
                                                           Pageable pageable);

    Page<Invoice> findAllByOrderByCreatedAtDesc(Pageable pageable);
}
