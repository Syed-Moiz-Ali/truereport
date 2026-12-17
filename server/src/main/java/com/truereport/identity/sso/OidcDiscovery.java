package com.truereport.identity.sso;

/**
 * M5-09: the subset of the OIDC provider metadata the login flow needs
 * (OpenID Connect Discovery 1.0 §3). {@code issuer} is exactly the configured
 * issuer string - the discovery response is rejected when it differs.
 */
public record OidcDiscovery(
        String issuer,
        String authorizationEndpoint,
        String tokenEndpoint,
        String jwksUri) {
}
