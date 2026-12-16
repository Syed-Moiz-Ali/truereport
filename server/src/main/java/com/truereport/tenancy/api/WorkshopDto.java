package com.truereport.tenancy.api;

import java.util.List;
import java.util.UUID;

/**
 * Workshop JSON shape. {@code enabledLanguages}/{@code defaultLanguage} are
 * the additive L4-01 organisation language scope (all platform languages and
 * the platform default when unset).
 */
public record WorkshopDto(UUID id, String name, String status, String contactEmail, long memberCount,
                         String timezone, List<String> enabledLanguages, String defaultLanguage) {

    public WorkshopDto {
        enabledLanguages = enabledLanguages == null ? List.of() : List.copyOf(enabledLanguages);
    }

    /** Legacy shape: no organisation scope known. */
    public WorkshopDto(UUID id, String name, String status, String contactEmail, long memberCount,
                       String timezone) {
        this(id, name, status, contactEmail, memberCount, timezone, List.of(), "en");
    }
}
