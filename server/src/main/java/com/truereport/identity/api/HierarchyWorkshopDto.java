package com.truereport.identity.api;

import java.util.List;
import java.util.UUID;

public record HierarchyWorkshopDto(
        UUID id,
        String name,
        String branchName,
        String status,
        String contactEmail,
        long memberCount,
        List<PlatformAccountDto> admins,
        List<PlatformAccountDto> technicians,
        String timezone,
        // L4-01 additive: organisation language scope (all + platform default
        // when unset). Old clients ignore the extra JSON fields.
        List<String> enabledLanguages,
        String defaultLanguage
) {
    public HierarchyWorkshopDto {
        enabledLanguages = enabledLanguages == null ? List.of() : List.copyOf(enabledLanguages);
    }

    /** Legacy shape: no organisation scope known. */
    public HierarchyWorkshopDto(UUID id, String name, String branchName, String status,
                                String contactEmail, long memberCount,
                                List<PlatformAccountDto> admins,
                                List<PlatformAccountDto> technicians, String timezone) {
        this(id, name, branchName, status, contactEmail, memberCount, admins, technicians,
                timezone, List.of(), "en");
    }
}
