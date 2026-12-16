package com.truereport.identity.api;

import java.util.List;
import java.util.UUID;

public record AuthResponse(
        String accessToken,
        String refreshToken,
        String tokenType,
        long expiresInSeconds,
        UserDto user,
        List<MembershipDto> memberships,
        boolean requiresTwoFactor,
        String challengeToken,
        // M1-03 additive fields (old clients ignore them).
        List<OrganisationDto> organisations,
        UUID activeOrganisationId,
        UUID activeWorkshopId,
        String scope
) {
    public AuthResponse {
        organisations = organisations == null ? List.of() : List.copyOf(organisations);
    }

    /** Legacy 8-arg shape: additive fields empty/null. */
    public AuthResponse(String accessToken, String refreshToken, String tokenType,
                        long expiresInSeconds, UserDto user, List<MembershipDto> memberships,
                        boolean requiresTwoFactor, String challengeToken) {
        this(accessToken, refreshToken, tokenType, expiresInSeconds, user, memberships,
                requiresTwoFactor, challengeToken, List.of(), null, null, null);
    }

    public static AuthResponse challenge(String challengeToken) {
        return new AuthResponse(null, null, null, 0, null, List.of(), true, challengeToken,
                List.of(), null, null, null);
    }
}
