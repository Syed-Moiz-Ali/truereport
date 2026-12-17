package com.truereport.identity;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

/** M5-01: one SSO config per organisation, keyed by the organisation id. */
public interface OrganisationSsoConfigRepository
        extends JpaRepository<OrganisationSsoConfig, UUID> {
}
