package com.truereport.identity.sso;

import com.truereport.shared.persistence.BaseEntity;
import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.util.UUID;

/**
 * M5-09: one external IdP subject ({@code sub}) from one organisation's SSO
 * provider linked to one global user (M5-enterprise §D, V183).
 *
 * <p>The subject is the stable matching key once a link exists - an IdP may
 * change a user's email, the {@code sub} does not. The database keeps
 * {@code (organisation_id, provider_subject)} and {@code (organisation_id,
 * user_id)} unique, so a user can never silently be re-linked to a second
 * subject in the same organisation (§G.2 conflict -> support path).
 */
@Entity
@Table(name = "org_sso_identities")
public class OrgSsoIdentity extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "organisation_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationId;

    @Column(name = "user_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID userId;

    @Column(name = "provider_subject", nullable = false, length = 190)
    private String providerSubject;

    protected OrgSsoIdentity() {
    }

    public OrgSsoIdentity(UUID organisationId, UUID userId, String providerSubject) {
        this.organisationId = organisationId;
        this.userId = userId;
        this.providerSubject = providerSubject;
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

    public String getProviderSubject() {
        return providerSubject;
    }
}
