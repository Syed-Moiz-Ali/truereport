package com.truereport.identity.sso;

/**
 * M5-09: a failure talking to (or trusting) the organisation's IdP. The
 * message is a short operational reason only - never a token, code, secret,
 * response body or IdP-supplied text, so it is safe to log.
 */
public class SsoProviderException extends RuntimeException {

    private final String reason;

    public SsoProviderException(String reason) {
        super(reason);
        this.reason = reason;
    }

    public SsoProviderException(String reason, Throwable cause) {
        super(reason, cause);
        this.reason = reason;
    }

    public String reason() {
        return reason;
    }
}
