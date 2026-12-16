package com.truereport.identity.api;

import java.util.UUID;

public record PlatformAdminDto(
        UUID userId,
        String displayName,
        String email,
        String emailMasked,
        String role,
        String status,
        // M2-01 additive: effective sub-role (OWNER | BILLING | SUPPORT_RO).
        String platformRole
) {
}
