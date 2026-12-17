package com.truereport.identity.sso;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.time.Duration;

/**
 * M5-09 tuning for the OIDC SSO login flow (M5-enterprise §E/§H).
 *
 * <p>IdP endpoints and credentials are per-organisation database config
 * (M5-01 {@code organisation_sso_configs}); these properties only tune the
 * flow: cache lifetimes, state lifetime, clock skew, HTTP timeouts and the
 * callback URL. Values are env-only in deployment (names in application.yml);
 * defaults keep a local/dev start working without any SSO env var.
 *
 * <p>{@code redirectUri} blank means "derive from the incoming request"
 * (scheme/host/port of the request that started the flow, stored with the
 * state so the token exchange reuses the exact same value). Set it explicitly
 * when the public callback URL differs from what the server sees (proxy).
 * {@code allowInsecureHttp} exists for hermetic tests only - production
 * issuers/endpoints must be https.
 */
@ConfigurationProperties(prefix = "truereport.sso")
public record SsoProperties(
        String redirectUri,
        Duration stateTtl,
        Duration discoveryCacheTtl,
        Duration jwksCacheTtl,
        Duration clockSkew,
        boolean allowInsecureHttp,
        long connectTimeoutMs,
        long requestTimeoutMs) {

    public SsoProperties {
        redirectUri = redirectUri == null ? "" : redirectUri.trim();
        stateTtl = stateTtl == null ? Duration.ofMinutes(10) : stateTtl;
        discoveryCacheTtl = discoveryCacheTtl == null ? Duration.ofHours(1) : discoveryCacheTtl;
        jwksCacheTtl = jwksCacheTtl == null ? Duration.ofHours(1) : jwksCacheTtl;
        clockSkew = clockSkew == null ? Duration.ofSeconds(60) : clockSkew;
        connectTimeoutMs = connectTimeoutMs <= 0 ? 5000 : connectTimeoutMs;
        requestTimeoutMs = requestTimeoutMs <= 0 ? 10000 : requestTimeoutMs;
    }
}
