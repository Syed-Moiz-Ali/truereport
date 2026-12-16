package com.truereport.identity.api;

import jakarta.validation.constraints.NotNull;

import java.util.UUID;

/** M1-03: POST /api/v1/auth/select-workshop body (organisationId optional guard). */
public record SelectWorkshopRequest(@NotNull UUID workshopId, UUID organisationId) {
}
