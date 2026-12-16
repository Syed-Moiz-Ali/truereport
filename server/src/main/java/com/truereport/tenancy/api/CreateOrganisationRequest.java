package com.truereport.tenancy.api;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

/**
 * M1-05 POST /api/v1/platform/organisations body (spec §F).
 *
 * <p>Structural validation is bean validation; the service adds slug
 * format/collision, IANA timezone and (new owner only) password policy checks.
 * {@code owner.temporaryPassword} is ignored when the email already belongs to
 * an eligible user - an existing account's password is never reset here.
 */
public record CreateOrganisationRequest(
        @Valid @NotNull OrganisationInput organisation,
        @Valid @NotNull BranchInput branch,
        @Valid @NotNull OwnerInput owner) {

    public record OrganisationInput(
            @NotBlank @Size(max = 200) String name,
            @Size(max = 120) String slug,
            @Size(max = 64) String timezone,
            @Email @Size(max = 320) String contactEmail,
            @Email @Size(max = 320) String billingEmail) {
    }

    public record BranchInput(@NotBlank @Size(max = 200) String name) {
    }

    public record OwnerInput(
            @Email @NotBlank @Size(max = 320) String email,
            @NotBlank @Size(max = 200) String displayName,
            @Size(max = 128) String temporaryPassword) {
    }
}
