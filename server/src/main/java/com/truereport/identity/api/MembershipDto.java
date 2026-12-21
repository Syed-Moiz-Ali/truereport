package com.truereport.identity.api;

import java.util.UUID;

public record MembershipDto(UUID workshopId, String workshopName, String role,
                            UUID organisationId, String organisationName, String orgRole,
                            String timezone) {

    /** M1-03 shape without the M0-05 timezone. */
    public MembershipDto(UUID workshopId, String workshopName, String role,
                         UUID organisationId, String organisationName, String orgRole) {
        this(workshopId, workshopName, role, organisationId, organisationName, orgRole, null);
    }

    /** Legacy 3-arg shape: org fields null. */
    public MembershipDto(UUID workshopId, String workshopName, String role) {
        this(workshopId, workshopName, role, null, null, null, null);
    }
}
