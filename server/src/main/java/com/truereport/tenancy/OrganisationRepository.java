package com.truereport.tenancy;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface OrganisationRepository extends JpaRepository<Organisation, UUID> {
    Optional<Organisation> findBySlug(String slug);

    boolean existsBySlug(String slug);

    /** M7-04: the single demo tenant, if it was ever provisioned. */
    Optional<Organisation> findFirstByIsDemoTrue();

    /** M7-04: cheap meter/sweep guard - never loads the organisation row. */
    boolean existsByIdAndIsDemoTrue(UUID id);
}
