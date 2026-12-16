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
@Table(name = "organisation_memberships")
public class OrganisationMembership extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "organisation_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationId;

    @Column(name = "user_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID userId;

    @Column(name = "org_role", nullable = false, length = 32)
    private String orgRole;

    @Column(name = "status", nullable = false, length = 32)
    private String status = "ACTIVE";

    @Column(name = "is_primary", nullable = false)
    private boolean primary;

    protected OrganisationMembership() {
    }

    public OrganisationMembership(UUID organisationId, UUID userId, String orgRole, boolean primary) {
        this.organisationId = organisationId;
        this.userId = userId;
        this.orgRole = orgRole;
        this.primary = primary;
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

    public UUID getOrganisationId() {
        return organisationId;
    }

    public UUID getUserId() {
        return userId;
    }

    public String getOrgRole() {
        return orgRole;
    }

    public String getStatus() {
        return status;
    }

    public boolean isPrimary() {
        return primary;
    }

    public void setOrganisationId(UUID organisationId) {
        this.organisationId = organisationId;
    }

    public void setUserId(UUID userId) {
        this.userId = userId;
    }

    public void setOrgRole(String orgRole) {
        this.orgRole = orgRole;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public void setPrimary(boolean primary) {
        this.primary = primary;
    }
}
