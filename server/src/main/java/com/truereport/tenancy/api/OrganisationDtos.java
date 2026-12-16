package com.truereport.tenancy.api;

import java.util.UUID;

/**
 * M1-05 minimal platform organisation JSON shapes (the full console is M2).
 * Additive only: existing workshop/platform payloads are unchanged.
 */
public final class OrganisationDtos {

    private OrganisationDtos() {
    }

    /** Organisation record as listed/detailed by the platform API. */
    public record OrganisationDto(UUID id, String name, String slug, String status,
                                  String timezone, String contactEmail, String billingEmail) {
    }

    /** One branch (workshop row) of an organisation. */
    public record BranchDto(UUID id, String name, String status, String timezone) {
    }

    /**
     * 201 body of POST /api/v1/platform/organisations: the organisation, its
     * first branch and the owner's ORG_OWNER membership id.
     */
    public record OrganisationCreatedDto(OrganisationDto organisation, BranchDto branch,
                                         UUID ownerMembershipId) {
    }
}
