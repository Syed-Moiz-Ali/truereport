package com.truereport.identity.sso;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

/** M5-09: subject and user lookups are unique per organisation (V183). */
public interface OrgSsoIdentityRepository extends JpaRepository<OrgSsoIdentity, UUID> {

    Optional<OrgSsoIdentity> findByOrganisationIdAndProviderSubject(UUID organisationId,
                                                                    String providerSubject);

    Optional<OrgSsoIdentity> findByOrganisationIdAndUserId(UUID organisationId, UUID userId);
}
