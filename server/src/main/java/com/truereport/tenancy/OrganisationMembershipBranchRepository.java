package com.truereport.tenancy;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface OrganisationMembershipBranchRepository
        extends JpaRepository<OrganisationMembershipBranch, UUID> {
    List<OrganisationMembershipBranch> findByOrganisationMembershipId(UUID organisationMembershipId);

    List<OrganisationMembershipBranch> findByWorkshopId(UUID workshopId);
}
