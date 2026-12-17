package com.truereport.identity.sso;

/**
 * M5-09: an ID token that failed validation. {@code reason} is a fixed short
 * code (algorithm/signature/issuer/audience/expired/nonce/...) for the audit
 * trail - it never carries token content or claims.
 */
public class SsoTokenException extends RuntimeException {

    private final String reason;

    public SsoTokenException(String reason) {
        super(reason);
        this.reason = reason;
    }

    public SsoTokenException(String reason, Throwable cause) {
        super(reason, cause);
        this.reason = reason;
    }

    public String reason() {
        return reason;
    }
}
