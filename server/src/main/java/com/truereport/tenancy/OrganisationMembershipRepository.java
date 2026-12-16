package com.truereport.tenancy;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface OrganisationMembershipRepository extends JpaRepository<OrganisationMembership, UUID> {
    List<OrganisationMembership> findByUserIdAndStatus(UUID userId, String status);

    List<OrganisationMembership> findByOrganisationIdAndStatus(UUID organisationId, String status);

    Optional<OrganisationMembership> findByOrganisationIdAndUserId(UUID organisationId, UUID userId);
}
