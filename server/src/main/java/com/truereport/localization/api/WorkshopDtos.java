package com.truereport.localization.api;

import java.util.List;
import java.util.UUID;

/**
 * Platform workshop JSON shape. Field-for-field identical to the workshop
 * DTO served by the tenancy module; duplicated here because Spring Modulith
 * does not expose the tenancy API package to other modules.
 */
public final class WorkshopDtos {

    private WorkshopDtos() {
    }

    /**
     * {@code enabledLanguages}/{@code defaultLanguage} are the additive
     * L4-01 organisation language scope (all platform languages and the
     * platform default when unset).
     */
    public record WorkshopDto(UUID id, String name, String status, String contactEmail,
                              long memberCount, String timezone,
                              List<String> enabledLanguages, String defaultLanguage) {
        public WorkshopDto {
            enabledLanguages = enabledLanguages == null ? List.of() : List.copyOf(enabledLanguages);
        }

        /** Legacy shape: no organisation scope known. */
        public WorkshopDto(UUID id, String name, String status, String contactEmail,
                           long memberCount, String timezone) {
            this(id, name, status, contactEmail, memberCount, timezone, List.of(), "en");
        }
    }
}
