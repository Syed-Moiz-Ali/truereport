package com.truereport.shared.error;

/**
 * M6-08 error-tracking seam (Q91: vendor-neutral). The shipped sink logs the
 * error as structured fields; a Sentry-compatible backend (hosted Sentry or
 * self-hosted GlitchTip) is fed by the optional minimal HTTP sender when
 * {@code SENTRY_DSN} is configured. Implementations must never block the
 * request thread and must never carry PII (emails, tokens, passwords).
 */
public interface ErrorTrackingService {

    /**
     * @param code      bounded server error code ({@code INTERNAL_ERROR} or an
     *                  {@link ApiException} code)
     * @param status    HTTP status (5xx only in practice)
     * @param path      handler template, never the concrete URI
     * @param requestId correlation id from {@code RequestIdFilter}
     * @param userId    caller id (uuid or {@code api-key:prefix}), never an email
     */
    record ErrorContext(String code, int status, String path, String requestId, String userId) {
    }

    void capture(Throwable error, ErrorContext context);
}
