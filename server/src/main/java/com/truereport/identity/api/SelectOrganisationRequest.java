package com.truereport.identity.api;

import jakarta.validation.constraints.NotNull;

import java.util.UUID;

/** M1-03: POST /api/v1/auth/select-organisation body. */
public record SelectOrganisationRequest(@NotNull UUID organisationId) {
}
