package com.truereport.tenancy;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface OrganisationMembershipRepository extends JpaRepository<OrganisationMembership, UUID> {
    List<OrganisationMembership> findByUserIdAndStatus(UUID userId, String status);

    List<OrganisationMembership> findByOrganisationIdAndStatus(UUID organisationId, String status);

    Optional<OrganisationMembership> findByOrganisationIdAndUserId(UUID organisationId, UUID userId);

    /**
     * M3-02 seat meter (spec M3-billing §C/§G.2, decision #5): distinct ACTIVE
     * users across the organisation - org memberships union every branch
     * membership - counted from DB state at check time (correct under
     * disable/enable, not a counter). The same person in two branches counts once.
     */
    @Query(value = """
            SELECT COUNT(*) FROM (
                SELECT m.user_id FROM organisation_memberships m
                JOIN users u ON u.id = m.user_id
                WHERE m.organisation_id = :organisationId
                  AND m.status = 'ACTIVE' AND u.status = 'ACTIVE'
                UNION
                SELECT m.user_id FROM workshop_memberships m
                JOIN workshops w ON w.id = m.workshop_id
                JOIN users u ON u.id = m.user_id
                WHERE w.organisation_id = :organisationId
                  AND m.status = 'ACTIVE' AND u.status = 'ACTIVE'
            ) seats
            """, nativeQuery = true)
    long countActiveSeatUsers(@Param("organisationId") UUID organisationId);
}
