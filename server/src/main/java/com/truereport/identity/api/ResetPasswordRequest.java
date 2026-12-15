package com.truereport.identity.api;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * Public password-reset submission (M0-06): the raw token from the emailed
 * link plus the new password. Complexity rules are enforced by
 * {@code PasswordPolicy} in the service (single source of truth).
 */
public record ResetPasswordRequest(
        @NotBlank String token,
        @NotBlank @Size(min = 12, max = 128) String newPassword
) {
}
