package com.truereport.identity.api;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record CreatePlatformAdminRequest(
        @Email @NotBlank String email,
        @NotBlank @Size(max = 200) String displayName,
        @NotBlank @Size(min = 12, max = 128) String temporaryPassword,
        // M2-01 optional: OWNER (default) | BILLING | SUPPORT_RO.
        @Size(max = 32) String platformRole
) {
}
