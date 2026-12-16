package com.truereport.tenancy;

import com.truereport.shared.persistence.BaseEntity;
import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.util.UUID;

@Entity
@Table(name = "organisation_membership_branches")
public class OrganisationMembershipBranch extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "organisation_membership_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationMembershipId;

    @Column(name = "workshop_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID workshopId;

    protected OrganisationMembershipBranch() {
    }

    public OrganisationMembershipBranch(UUID organisationMembershipId, UUID workshopId) {
        this.organisationMembershipId = organisationMembershipId;
        this.workshopId = workshopId;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    public UUID getId() {
        return id;
    }

    public UUID getOrganisationMembershipId() {
        return organisationMembershipId;
    }

    public UUID getWorkshopId() {
        return workshopId;
    }

    public void setOrganisationMembershipId(UUID organisationMembershipId) {
        this.organisationMembershipId = organisationMembershipId;
    }

    public void setWorkshopId(UUID workshopId) {
        this.workshopId = workshopId;
    }
}
