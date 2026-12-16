package com.truereport.identity.api;

import java.util.UUID;

/** M1-03 additive DTO: one accessible organisation in AuthResponse/MeResponse. */
public record OrganisationDto(UUID id, String name, String slug, String role) {
}
