package com.truereport.identity.api;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * M7-01 public signup bodies (M7-go-to-market §F).
 *
 * <p>{@code CompleteRequest} carries the §F profile fields plus
 * {@code completionToken} - the short-lived credential returned by
 * {@code /verify} (the spec's "public (credential)" transport; §F lists no
 * body field for it, a body field keeps every client on one JSON contract).
 */
public final class SignupDtos {

    private SignupDtos() {
    }

    /**
     * POST /api/v1/public/signup/request-verification body.
     *
     * <p>{@code captchaToken} is the optional M7-02 provider token
     * ({@code cf-turnstile-response} / {@code h-captcha-response}); it is
     * ignored while captcha is disabled (Q95 default), so M7-01 clients keep
     * working unchanged.
     */
    public record RequestVerificationRequest(
            @Email @NotBlank @Size(max = 320) String email,
            @Size(max = 2048) String captchaToken) {
    }

    /** POST /api/v1/public/signup/verify body. */
    public record VerifyRequest(@NotBlank @Size(max = 128) String token) {
    }

    /** POST /api/v1/public/signup/complete body. */
    public record CompleteRequest(
            @NotBlank @Size(max = 128) String completionToken,
            @NotBlank @Size(max = 200) String orgName,
            @NotBlank @Size(max = 200) String branchName,
            @NotBlank @Size(max = 200) String ownerName,
            @NotBlank @Size(max = 128) String password) {
    }

    /** Short-lived completion credential returned by verify. */
    public record VerifyResponse(String completionToken, long expiresInSeconds) {
    }
}
