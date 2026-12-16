package com.truereport.identity.api;

import java.util.UUID;

public record MembershipDto(UUID workshopId, String workshopName, String role,
                            UUID organisationId, String organisationName, String orgRole) {

    /** Legacy 3-arg shape: org fields null. */
    public MembershipDto(UUID workshopId, String workshopName, String role) {
        this(workshopId, workshopName, role, null, null, null);
    }
}
