package com.truereport.identity.sso;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.nimbusds.jose.jwk.JWK;
import com.nimbusds.jose.jwk.JWKSet;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * M5-09: the only code that talks to an organisation's OIDC provider
 * (M5-enterprise §E/§H).
 *
 * <p>Performs discovery ({@code <issuer>/.well-known/openid-configuration},
 * cached for {@code discovery-cache-ttl}, default 1h), JWKS retrieval (cached,
 * refreshed early when the ID token names an unknown {@code kid}) and the
 * authorization-code token exchange. Bounded connect/request timeouts and no
 * redirect following on every call.
 *
 * <p>Hardening: endpoints must be https (the {@code allow-insecure-http} test
 * flag is the only exception), the discovery document's {@code issuer} must
 * equal the configured issuer exactly, and nothing secret - client secret,
 * code, tokens, response bodies - is ever logged or embedded in an exception
 * message; failures surface as {@link SsoProviderException} with a short
 * reason and the HTTP status at most.
 */
@Component
public class OidcProviderClient {

    private static final Duration MIN_REFRESH_INTERVAL = Duration.ofMinutes(1);
    private static final int MAX_RESPONSE_BYTES = 1_000_000;

    private final HttpClient http;
    private final ObjectMapper objectMapper;
    private final SsoProperties properties;
    private final Clock clock;
    private final Map<String, CacheEntry<OidcDiscovery>> discoveryCache = new ConcurrentHashMap<>();
    private final Map<String, CacheEntry<JWKSet>> jwksCache = new ConcurrentHashMap<>();

    private record CacheEntry<T>(T value, Instant fetchedAt) {
        boolean stale(Instant now, Duration ttl) {
            return !now.isBefore(fetchedAt.plus(ttl));
        }
    }

    public OidcProviderClient(SsoProperties properties, ObjectMapper objectMapper, Clock clock) {
        this.properties = properties;
        this.objectMapper = objectMapper;
        this.clock = clock;
        this.http = HttpClient.newBuilder()
                .connectTimeout(Duration.ofMillis(properties.connectTimeoutMs()))
                .followRedirects(HttpClient.Redirect.NEVER)
                .build();
    }

    /** Discovery document for the issuer, cached; issuer mismatch is a failure. */
    public OidcDiscovery discovery(String issuer) {
        Instant now = clock.instant();
        CacheEntry<OidcDiscovery> cached = discoveryCache.get(issuer);
        if (cached != null && !cached.stale(now, properties.discoveryCacheTtl())) {
            return cached.value();
        }
        String base = issuer.endsWith("/") ? issuer.substring(0, issuer.length() - 1) : issuer;
        JsonNode body = fetchJson(endpoint(URI.create(base + "/.well-known/openid-configuration")));
        String discoveredIssuer = text(body, "issuer");
        if (!issuer.equals(discoveredIssuer)) {
            throw new SsoProviderException("discovery issuer does not match the configured issuer");
        }
        OidcDiscovery discovery = new OidcDiscovery(discoveredIssuer,
                endpointText(body, "authorization_endpoint"),
                endpointText(body, "token_endpoint"),
                endpointText(body, "jwks_uri"));
        discoveryCache.put(issuer, new CacheEntry<>(discovery, now));
        return discovery;
    }

    /**
     * Signing keys from the provider's JWKS, cached. A {@code kid} missing from
     * a fresh cache triggers one early refresh (key rotation) no more than once
     * a minute per JWKS URI.
     */
    public List<JWK> signingKeys(String jwksUri, String keyId) {
        Instant now = clock.instant();
        CacheEntry<JWKSet> cached = jwksCache.get(jwksUri);
        boolean unknownKid = keyId != null && cached != null
                && cached.value().getKeyByKeyId(keyId) == null;
        if (cached == null || cached.stale(now, properties.jwksCacheTtl())
                || (unknownKid && !now.isBefore(cached.fetchedAt().plus(MIN_REFRESH_INTERVAL)))) {
            cached = fetchJwks(jwksUri, now);
        }
        return cached.value().getKeys();
    }

    /**
     * Authorization-code exchange at the token endpoint (RFC 6749 §4.1.3,
     * client_secret_basic per §2.3.1). Returns the parsed token response; the
     * caller validates the ID token before trusting anything in it.
     */
    public JsonNode exchangeCode(OidcDiscovery discovery, String code, String redirectUri,
                                 String clientId, String clientSecret) {
        String form = "grant_type=authorization_code"
                + "&code=" + encode(code)
                + "&redirect_uri=" + encode(redirectUri);
        String basic = Base64.getEncoder().encodeToString(
                (encode(clientId) + ":" + encode(clientSecret)).getBytes(StandardCharsets.UTF_8));
        HttpRequest request = HttpRequest.newBuilder(endpoint(URI.create(discovery.tokenEndpoint())))
                .timeout(Duration.ofMillis(properties.requestTimeoutMs()))
                .header("Content-Type", "application/x-www-form-urlencoded")
                .header("Accept", "application/json")
                .header("Authorization", "Basic " + basic)
                .POST(HttpRequest.BodyPublishers.ofString(form, StandardCharsets.UTF_8))
                .build();
        HttpResponse<String> response = send(request);
        if (response.statusCode() != 200) {
            throw new SsoProviderException("token endpoint returned HTTP " + response.statusCode());
        }
        return parse(response.body());
    }

    private CacheEntry<JWKSet> fetchJwks(String jwksUri, Instant now) {
        JsonNode body = fetchJson(endpoint(URI.create(jwksUri)));
        JWKSet set;
        try {
            set = JWKSet.parse(objectMapper.writeValueAsString(body));
        } catch (Exception exception) {
            throw new SsoProviderException("JWKS is invalid", exception);
        }
        CacheEntry<JWKSet> entry = new CacheEntry<>(set, now);
        jwksCache.put(jwksUri, entry);
        return entry;
    }

    private JsonNode fetchJson(URI uri) {
        HttpRequest request = HttpRequest.newBuilder(uri)
                .timeout(Duration.ofMillis(properties.requestTimeoutMs()))
                .header("Accept", "application/json")
                .GET()
                .build();
        HttpResponse<String> response = send(request);
        if (response.statusCode() != 200) {
            throw new SsoProviderException("provider returned HTTP " + response.statusCode());
        }
        return parse(response.body());
    }

    private HttpResponse<String> send(HttpRequest request) {
        try {
            return http.send(request, HttpResponse.BodyHandlers.ofString());
        } catch (IOException exception) {
            throw new SsoProviderException("provider unreachable", exception);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new SsoProviderException("provider call interrupted", exception);
        }
    }

    private JsonNode parse(String body) {
        if (body == null || body.length() > MAX_RESPONSE_BYTES) {
            throw new SsoProviderException("provider response is empty or too large");
        }
        try {
            JsonNode node = objectMapper.readTree(body);
            if (node == null || !node.isObject()) {
                throw new SsoProviderException("provider response is not a JSON object");
            }
            return node;
        } catch (IOException exception) {
            throw new SsoProviderException("provider response is not JSON", exception);
        }
    }

    /** https (or http only under the explicit test flag), absolute, no userinfo. */
    private URI endpoint(URI uri) {
        boolean schemeOk = uri.getScheme() != null
                && (uri.getScheme().equalsIgnoreCase("https")
                        || (properties.allowInsecureHttp() && uri.getScheme().equalsIgnoreCase("http")));
        if (!schemeOk || uri.getHost() == null || uri.getHost().isBlank()
                || uri.getUserInfo() != null || uri.getFragment() != null) {
            throw new SsoProviderException("provider endpoint is not a valid https URL");
        }
        return uri;
    }

    private String endpointText(JsonNode body, String field) {
        String value = text(body, field);
        if (value.isBlank()) {
            throw new SsoProviderException("discovery is missing " + field);
        }
        try {
            return endpoint(URI.create(value)).toString();
        } catch (IllegalArgumentException exception) {
            throw new SsoProviderException("discovery " + field + " is not a URL", exception);
        }
    }

    private static String text(JsonNode body, String field) {
        JsonNode value = body.get(field);
        return value == null || !value.isTextual() ? "" : value.asText();
    }

    private static String encode(String value) {
        return URLEncoder.encode(value == null ? "" : value, StandardCharsets.UTF_8);
    }
}
