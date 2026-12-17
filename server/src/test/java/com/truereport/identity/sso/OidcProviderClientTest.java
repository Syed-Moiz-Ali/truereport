package com.truereport.identity.sso;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.util.Base64;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-09: the provider client is hermetic against an in-process JDK HttpServer -
 * discovery parsing + caching, exact issuer match, https-only unless the
 * explicit test flag is on, JWKS parsing, and the token exchange contract
 * (form body, client_secret_basic, no secret in failures).
 */
class OidcProviderClientTest {

    private HttpServer idp;
    private String issuer;
    private final ObjectMapper objectMapper = new ObjectMapper();
    private final AtomicInteger discoveryCalls = new AtomicInteger();
    private final AtomicReference<String> discoveryIssuer = new AtomicReference<>();
    private final AtomicReference<String> tokenStatus = new AtomicReference<>("200");
    private final List<String> tokenRequests = new CopyOnWriteArrayList<>();
    private final List<String> tokenAuthorizations = new CopyOnWriteArrayList<>();
    private RSAKey signingKey;

    @BeforeEach
    void setUp() throws Exception {
        signingKey = new RSAKeyGenerator(2048).keyID("kid-1").generate();
        idp = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        issuer = "http://127.0.0.1:" + idp.getAddress().getPort();
        discoveryIssuer.set(issuer);
        idp.createContext("/.well-known/openid-configuration", exchange -> {
            discoveryCalls.incrementAndGet();
            respond(exchange, 200, """
                    {"issuer":"%s","authorization_endpoint":"%s/authorize",
                     "token_endpoint":"%s/token","jwks_uri":"%s/jwks"}
                    """.formatted(discoveryIssuer.get(), issuer, issuer, issuer));
        });
        idp.createContext("/jwks", exchange ->
                respond(exchange, 200, new JWKSet(signingKey.toPublicJWK()).toString()));
        idp.createContext("/token", exchange -> {
            tokenRequests.add(new String(exchange.getRequestBody().readAllBytes(),
                    StandardCharsets.UTF_8));
            tokenAuthorizations.add(exchange.getRequestHeaders().getFirst("Authorization"));
            if ("200".equals(tokenStatus.get())) {
                respond(exchange, 200, "{\"id_token\":\"header.payload.signature\"}");
            } else {
                respond(exchange, Integer.parseInt(tokenStatus.get()),
                        "{\"error\":\"super-secret-error-detail\"}");
            }
        });
        idp.start();
    }

    @AfterEach
    void tearDown() {
        idp.stop(0);
    }

    private OidcProviderClient client(boolean allowInsecureHttp) {
        return new OidcProviderClient(new SsoProperties("", Duration.ofMinutes(10),
                Duration.ofHours(1), Duration.ofHours(1), Duration.ofSeconds(60),
                allowInsecureHttp, 2000, 2000), objectMapper, Clock.systemUTC());
    }

    private static void respond(com.sun.net.httpserver.HttpExchange exchange, int status,
                                String body) throws java.io.IOException {
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", "application/json");
        exchange.sendResponseHeaders(status, bytes.length);
        exchange.getResponseBody().write(bytes);
        exchange.close();
    }

    @Test
    void discoveryParsesAndCachesPerIssuer() {
        OidcProviderClient client = client(true);
        OidcDiscovery discovery = client.discovery(issuer);
        assertEquals(issuer, discovery.issuer());
        assertEquals(issuer + "/authorize", discovery.authorizationEndpoint());
        assertEquals(issuer + "/token", discovery.tokenEndpoint());
        assertEquals(issuer + "/jwks", discovery.jwksUri());
        client.discovery(issuer);
        client.discovery(issuer);
        assertEquals(1, discoveryCalls.get(), "discovery must be cached for the TTL");
    }

    @Test
    void issuerMismatchIsRejected() {
        discoveryIssuer.set("http://127.0.0.1:1/other");
        assertThrows(SsoProviderException.class, () -> client(true).discovery(issuer));
    }

    @Test
    void httpEndpointsRequireTheExplicitTestFlag() {
        SsoProviderException exception = assertThrows(SsoProviderException.class,
                () -> client(false).discovery(issuer));
        assertEquals("provider endpoint is not a valid https URL", exception.getMessage());
    }

    @Test
    void jwksIsFetchedAndParsed() {
        List<com.nimbusds.jose.jwk.JWK> keys = client(true).signingKeys(issuer + "/jwks", "kid-1");
        assertEquals(1, keys.size());
        assertEquals("kid-1", keys.get(0).getKeyID());
        assertTrue(keys.get(0).isPrivate() == false);
    }

    @Test
    void tokenExchangeSendsFormAndBasicAuth() {
        OidcProviderClient client = client(true);
        OidcDiscovery discovery = client.discovery(issuer);
        var response = client.exchangeCode(discovery, "the-code", issuer + "/callback",
                "the-client", "the-secret");
        assertEquals("header.payload.signature", response.get("id_token").asText());
        assertEquals(1, tokenRequests.size());
        String form = tokenRequests.get(0);
        assertTrue(form.contains("grant_type=authorization_code"), form);
        assertTrue(form.contains("code=the-code"), form);
        assertTrue(form.contains("redirect_uri=" +
                java.net.URLEncoder.encode(issuer + "/callback", StandardCharsets.UTF_8)), form);
        String expected = "Basic " + Base64.getEncoder().encodeToString(
                "the-client:the-secret".getBytes(StandardCharsets.UTF_8));
        assertEquals(expected, tokenAuthorizations.get(0));
    }

    @Test
    void tokenExchangeFailureNeverLeaksTheProviderBodyOrSecret() {
        tokenStatus.set("400");
        OidcProviderClient client = client(true);
        OidcDiscovery discovery = client.discovery(issuer);
        SsoProviderException exception = assertThrows(SsoProviderException.class,
                () -> client.exchangeCode(discovery, "c", issuer + "/callback", "id", "the-secret"));
        assertTrue(exception.getMessage().contains("HTTP 400"), exception.getMessage());
        assertFalse(exception.getMessage().contains("super-secret-error-detail"));
        assertFalse(exception.getMessage().contains("the-secret"));
    }
}
