package com.truereport.identity.api;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;

/**
 * Public forgot-password request (M0-06). Named distinctly from the
 * admin-set {@link PasswordResetRequest} DTO used by staff endpoints.
 */
public record ForgotPasswordRequest(
        @Email @NotBlank String email
) {
}
