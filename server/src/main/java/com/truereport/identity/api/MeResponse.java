package com.truereport.identity.api;

import java.util.List;
import java.util.UUID;

public record MeResponse(UserDto user, List<MembershipDto> memberships,
                         List<OrganisationDto> organisations,
                         UUID activeOrganisationId, UUID activeWorkshopId, String scope) {

    public MeResponse {
        organisations = organisations == null ? List.of() : List.copyOf(organisations);
    }

    /** Legacy 2-arg shape: additive fields empty/null. */
    public MeResponse(UserDto user, List<MembershipDto> memberships) {
        this(user, memberships, List.of(), null, null, null);
    }
}
