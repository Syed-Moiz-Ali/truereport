package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.RSASSASigner;
import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import com.truereport.identity.sso.OrgSsoIdentityRepository;
import com.truereport.shared.security.SecretCipher;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembership;
import com.truereport.tenancy.OrganisationMembershipRepository;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.TestPropertySource;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.URLDecoder;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Date;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-09 end to end (M5-enterprise §C/§F/§G/§J/§L): the full browser OIDC flow
 * against a fake IdP - in-process JDK HttpServer serving discovery, JWKS and the
 * token endpoint, with an RSA keypair generated in the test. No real network.
 *
 * <p>Proves: existing-user login mints the normal M1-03 session and links the
 * subject; JIT provisioning creates user + org membership only when enabled
 * (403 otherwise); state is single-use; bad signature, expired token, wrong
 * nonce and unverified email are rejected; unknown org / disabled config /
 * suspended org return 404/404/403; and every outcome is audited.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        // The fake IdP is http on loopback; production requires https.
        "truereport.sso.allow-insecure-http=true",
})
class SsoLoginIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String CODE = "test-code";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private SecretCipher cipher;
    @Autowired
    private UserRepository users;
    @Autowired
    private PasswordEncoder passwordEncoder;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private OrganisationMembershipRepository orgMemberships;
    @Autowired
    private OrgSsoIdentityRepository identities;

    @LocalServerPort
    private int port;

    private HttpServer idp;
    private String issuer;
    private RSAKey signingKey;
    private String run;
    private String clientId;
    private String clientSecret;

    private volatile String lastNonce;
    private volatile String lastRedirectUri;
    private volatile Supplier<String> idTokenSupplier;

    private final List<UUID> organisationIds = new ArrayList<>();
    private final List<UUID> userIds = new ArrayList<>();

    private record Org(UUID id, String slug) {
    }

    private record Callback(int status, JsonNode body, String raw) {
    }

    // ------------------------------------------------------------------ setup

    @BeforeEach
    void setUp() throws Exception {
        run = RUN + UUID.randomUUID().toString().substring(0, 6);
        clientId = "tr-client-" + run;
        clientSecret = "tr-secret-" + run;
        signingKey = new RSAKeyGenerator(2048).keyID("kid-" + run).generate();
        idp = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        issuer = "http://127.0.0.1:" + idp.getAddress().getPort();
        idp.createContext("/.well-known/openid-configuration", exchange -> respond(exchange, 200, """
                {"issuer":"%s","authorization_endpoint":"%s/authorize",
                 "token_endpoint":"%s/token","jwks_uri":"%s/jwks"}
                """.formatted(issuer, issuer, issuer, issuer)));
        idp.createContext("/jwks", exchange ->
                respond(exchange, 200, new JWKSet(signingKey.toPublicJWK()).toString()));
        idp.createContext("/token", exchange -> {
            String form = new String(exchange.getRequestBody().readAllBytes(),
                    StandardCharsets.UTF_8);
            String authorization = exchange.getRequestHeaders().getFirst("Authorization");
            String expected = "Basic " + Base64.getEncoder().encodeToString(
                    (clientId + ":" + clientSecret).getBytes(StandardCharsets.UTF_8));
            boolean valid = form.contains("code=" + URLEncoder.encode(CODE, StandardCharsets.UTF_8))
                    && form.contains("redirect_uri="
                    + URLEncoder.encode(lastRedirectUri, StandardCharsets.UTF_8))
                    && expected.equals(authorization);
            if (!valid) {
                respond(exchange, 400, "{\"error\":\"invalid_request\"}");
                return;
            }
            Supplier<String> supplier = idTokenSupplier;
            if (supplier == null) {
                respond(exchange, 400, "{\"error\":\"no_token_configured\"}");
                return;
            }
            respond(exchange, 200, "{\"access_token\":\"at\",\"token_type\":\"Bearer\","
                    + "\"id_token\":\"" + supplier.get() + "\"}");
        });
        idp.start();
    }

    @AfterEach
    void cleanup() {
        try {
            if (idp != null) {
                idp.stop(0);
            }
            for (UUID orgId : organisationIds) {
                String uuid = orgId.toString();
                jdbc.update("DELETE FROM sso_login_states WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", uuid);
                jdbc.update("DELETE FROM org_sso_identities WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", uuid);
                jdbc.update("DELETE FROM organisation_sso_configs WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", uuid);
                jdbc.update("DELETE FROM organisation_memberships WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", uuid);
                // platform_audit_events.organisation_id is VARCHAR(36) (V166).
                jdbc.update("DELETE FROM platform_audit_events WHERE organisation_id = ?", uuid);
            }
            for (UUID userId : userIds) {
                jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))", userId.toString());
                jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))", userId.toString());
            }
            for (UUID orgId : organisationIds) {
                jdbc.update("DELETE FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))", orgId.toString());
            }
        } finally {
            organisationIds.clear();
            userIds.clear();
        }
    }

    // --------------------------------------------------------------- fixtures

    private Org createOrganisation(String status) {
        String slug = "m509-" + run + "-" + UUID.randomUUID().toString().substring(0, 6);
        Organisation organisation = new Organisation("M5-09 Org " + slug, slug);
        organisation.setStatus(status);
        organisation = organisations.save(organisation);
        organisationIds.add(organisation.getId());
        return new Org(organisation.getId(), organisation.getSlug());
    }

    private void configureSso(Org org, boolean enabled, boolean jit) {
        jdbc.update("""
                INSERT INTO organisation_sso_configs
                    (organisation_id, provider_type, issuer_url, client_id, client_secret_enc,
                     scopes, enabled, jit_provisioning, created_by, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), 'OIDC', ?, ?, ?, 'openid email profile',
                        ?, ?, NULL, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """, org.id().toString(), issuer, clientId, cipher.encrypt(clientSecret),
                enabled, jit);
    }

    private User createUser(String email) {
        User user = users.save(new User(email, passwordEncoder.encode("unused-" + run),
                "M5-09 " + email));
        userIds.add(user.getId());
        return user;
    }

    private void idTokenFor(String email) {
        idTokenFor(signingKey, email, builder -> {
        });
    }

    private void idTokenFor(RSAKey key, String email, Consumer<JWTClaimsSet.Builder> customiser) {
        idTokenSupplier = () -> idToken(key, email, customiser);
    }

    private String idToken(RSAKey key, String email, Consumer<JWTClaimsSet.Builder> customiser) {
        JWTClaimsSet.Builder claims = new JWTClaimsSet.Builder()
                .issuer(issuer)
                .audience(clientId)
                .subject("sub-" + run)
                .claim("email", email)
                .claim("email_verified", true)
                .claim("nonce", lastNonce)
                .issueTime(Date.from(Instant.now().minusSeconds(5)))
                .expirationTime(Date.from(Instant.now().plusSeconds(300)));
        customiser.accept(claims);
        try {
            SignedJWT jwt = new SignedJWT(new JWSHeader.Builder(JWSAlgorithm.RS256)
                    .keyID(key.getKeyID()).build(), claims.build());
            jwt.sign(new RSASSASigner(key));
            return jwt.serialize();
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    // ----------------------------------------------------------------- driving

    private HttpResponse<String> get(String path) throws Exception {
        HttpClient client = HttpClient.newBuilder()
                .followRedirects(HttpClient.Redirect.NEVER).build();
        return client.send(HttpRequest.newBuilder(
                        URI.create("http://localhost:" + port + path)).GET().build(),
                HttpResponse.BodyHandlers.ofString());
    }

    private String start(Org org) throws Exception {
        HttpResponse<String> response = get("/api/v1/auth/sso/" + org.slug() + "/login");
        assertEquals(302, response.statusCode(), response.body());
        URI location = URI.create(response.headers().firstValue("Location").orElseThrow());
        Map<String, String> params = queryParams(location);
        assertEquals("code", params.get("response_type"));
        assertEquals(clientId, params.get("client_id"));
        assertEquals("openid email profile", params.get("scope"));
        lastNonce = params.get("nonce");
        lastRedirectUri = params.get("redirect_uri");
        return params.get("state");
    }

    private Callback callback(String state, String code) throws Exception {
        return callback(state, code, null);
    }

    private Callback callback(String state, String code, String error) throws Exception {
        StringBuilder path = new StringBuilder("/api/v1/auth/sso/callback?state=")
                .append(URLEncoder.encode(state, StandardCharsets.UTF_8));
        if (code != null) {
            path.append("&code=").append(URLEncoder.encode(code, StandardCharsets.UTF_8));
        }
        if (error != null) {
            path.append("&error=").append(URLEncoder.encode(error, StandardCharsets.UTF_8));
        }
        HttpResponse<String> response = get(path.toString());
        JsonNode body = response.body() == null || response.body().isBlank()
                ? null : objectMapper.readTree(response.body());
        return new Callback(response.statusCode(), body, response.body());
    }

    private static Map<String, String> queryParams(URI uri) {
        Map<String, String> params = new LinkedHashMap<>();
        String raw = uri.getRawQuery();
        if (raw == null) {
            return params;
        }
        for (String pair : raw.split("&")) {
            int index = pair.indexOf('=');
            if (index > 0) {
                params.put(URLDecoder.decode(pair.substring(0, index), StandardCharsets.UTF_8),
                        URLDecoder.decode(pair.substring(index + 1), StandardCharsets.UTF_8));
            }
        }
        return params;
    }

    private int count(String sql, Object... args) {
        Integer value = jdbc.queryForObject(sql, Integer.class, args);
        return value == null ? 0 : value;
    }

    private static void respond(HttpExchange exchange, int status, String body) throws IOException {
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", "application/json");
        exchange.sendResponseHeaders(status, bytes.length);
        exchange.getResponseBody().write(bytes);
        exchange.close();
    }

    // ------------------------------------------------------------------- tests

    @Test
    void existingUserLogsInLinksIdentityAndMintsTheNormalM103Session() throws Exception {
        Org org = createOrganisation("ACTIVE");
        configureSso(org, true, false);
        User user = createUser("m509.existing." + run + "@truereport.test");
        orgMemberships.save(new OrganisationMembership(org.id(), user.getId(), "ORG_ADMIN", true));
        idTokenFor(user.getEmail());

        String state = start(org);
        Callback result = callback(state, CODE);

        assertEquals(200, result.status(), result.raw());
        assertEquals("Bearer", result.body().get("tokenType").asText());
        assertFalse(result.body().get("accessToken").asText().isBlank());
        assertFalse(result.body().get("refreshToken").asText().isBlank());
        assertEquals("ORG", result.body().get("scope").asText());
        assertEquals(org.id().toString(), result.body().get("activeOrganisationId").asText());
        assertEquals(user.getEmail(), result.body().get("user").get("email").asText());
        assertEquals(org.id().toString(),
                result.body().get("organisations").get(0).get("id").asText());
        // The link is durable (sub preferred over email next time) and the
        // state row was consumed.
        assertEquals(1, count("SELECT COUNT(*) FROM org_sso_identities "
                        + "WHERE organisation_id = UNHEX(REPLACE(?, '-', '')) AND provider_subject = ?",
                org.id().toString(), "sub-" + run));
        assertEquals(1, count("SELECT COUNT(*) FROM sso_login_states "
                        + "WHERE organisation_id = UNHEX(REPLACE(?, '-', '')) AND consumed_at IS NOT NULL",
                org.id().toString()));
        assertEquals(1, count("SELECT COUNT(*) FROM platform_audit_events "
                + "WHERE action_code = 'SSO_LOGIN' AND organisation_id = ?", org.id().toString()));
        // Never a password login: the refresh family carries the SSO selection.
        assertEquals(1, count("SELECT COUNT(*) FROM refresh_tokens "
                + "WHERE user_id = UNHEX(REPLACE(?, '-', '')) AND scope = 'ORG'", user.getId().toString()));
    }

    @Test
    void secondLoginMatchesBySubjectEvenWhenTheEmailClaimChanged() throws Exception {
        Org org = createOrganisation("ACTIVE");
        configureSso(org, true, false);
        User user = createUser("m509.subject." + run + "@truereport.test");
        orgMemberships.save(new OrganisationMembership(org.id(), user.getId(), "ORG_ADMIN", true));
        idTokenFor(user.getEmail());
        assertEquals(200, callback(start(org), CODE).status());

        // Same sub, different email: the identity row wins, no second user.
        idTokenFor("renamed." + run + "@truereport.test");
        Callback second = callback(start(org), CODE);
        assertEquals(200, second.status(), second.raw());
        assertEquals(user.getId().toString(), second.body().get("user").get("id").asText());
    }

    @Test
    void jitProvisioningCreatesUserAndOrgMembershipOnlyWhenEnabled() throws Exception {
        Org org = createOrganisation("ACTIVE");
        configureSso(org, true, true);
        String email = "m509.jit." + run + "@truereport.test";
        idTokenFor(email);

        Callback result = callback(start(org), CODE);

        assertEquals(200, result.status(), result.raw());
        User created = users.findByEmailNormalized(email).orElseThrow();
        userIds.add(created.getId());
        assertEquals(1, count("SELECT COUNT(*) FROM organisation_memberships "
                        + "WHERE organisation_id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND user_id = UNHEX(REPLACE(?, '-', '')) AND org_role = 'AREA_MANAGER'",
                org.id().toString(), created.getId().toString()));
        String audit = jdbc.queryForObject("SELECT after_json FROM platform_audit_events "
                + "WHERE action_code = 'SSO_LOGIN' AND organisation_id = ?", String.class,
                org.id().toString());
        assertTrue(audit.contains("\"jitProvisioned\":true"), audit);
    }

    @Test
    void jitDisabledIs403AndCreatesNothing() throws Exception {
        Org org = createOrganisation("ACTIVE");
        configureSso(org, true, false);
        String email = "m509.nojit." + run + "@truereport.test";
        idTokenFor(email);

        Callback result = callback(start(org), CODE);

        assertEquals(403, result.status(), result.raw());
        assertEquals("SSO_JIT_DISABLED", result.body().get("code").asText());
        assertTrue(users.findByEmailNormalized(email).isEmpty());
        assertEquals(0, count("SELECT COUNT(*) FROM org_sso_identities "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", org.id().toString()));
        assertEquals(1, count("SELECT COUNT(*) FROM platform_audit_events "
                + "WHERE action_code = 'SSO_LOGIN_FAILED' AND reason = 'SSO_JIT_DISABLED' "
                + "AND organisation_id = ?", org.id().toString()));
    }

    @Test
    void stateIsSingleUse() throws Exception {
        Org org = createOrganisation("ACTIVE");
        configureSso(org, true, false);
        User user = createUser("m509.replay." + run + "@truereport.test");
        orgMemberships.save(new OrganisationMembership(org.id(), user.getId(), "ORG_ADMIN", true));
        idTokenFor(user.getEmail());
        String state = start(org);
        assertEquals(200, callback(state, CODE).status());

        Callback replay = callback(state, CODE);
        assertEquals(401, replay.status(), replay.raw());
        assertEquals("AUTH_SSO_STATE_INVALID", replay.body().get("code").asText());
    }

    @Test
    void forgedStateIsRejected() throws Exception {
        Callback result = callback("forged-state-value", CODE);
        assertEquals(401, result.status(), result.raw());
        assertEquals("AUTH_SSO_STATE_INVALID", result.body().get("code").asText());
    }

    @Test
    void badSignatureExpiredTokenAndWrongNonceAreRejected() throws Exception {
        Org org = createOrganisation("ACTIVE");
        configureSso(org, true, false);
        User user = createUser("m509.tokens." + run + "@truereport.test");
        orgMemberships.save(new OrganisationMembership(org.id(), user.getId(), "ORG_ADMIN", true));

        idTokenFor(new RSAKeyGenerator(2048).keyID("kid-" + run).generate(), user.getEmail(),
                builder -> {
                });
        assertTokenRejected(org, "TOKEN_INVALID");

        idTokenFor(signingKey, user.getEmail(),
                builder -> builder.expirationTime(Date.from(Instant.now().minusSeconds(3600))));
        assertTokenRejected(org, "TOKEN_INVALID");

        idTokenFor(signingKey, user.getEmail(), builder -> builder.claim("nonce", "other-nonce"));
        assertTokenRejected(org, "TOKEN_INVALID");

        idTokenFor(signingKey, user.getEmail(), builder -> builder.claim("email_verified", false));
        assertTokenRejected(org, "TOKEN_INVALID");
        // Nothing was linked by any of the rejected attempts.
        assertEquals(0, count("SELECT COUNT(*) FROM org_sso_identities "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", org.id().toString()));
    }

    private void assertTokenRejected(Org org, String reason) throws Exception {
        Callback result = callback(start(org), CODE);
        assertEquals(401, result.status(), result.raw());
        assertEquals("AUTH_SSO_FAILED", result.body().get("code").asText());
        assertEquals(1, count("SELECT COUNT(*) FROM platform_audit_events "
                        + "WHERE action_code = 'SSO_LOGIN_FAILED' AND reason = ? AND organisation_id = ?",
                reason, org.id().toString()), "one failure audit for " + reason);
        jdbc.update("DELETE FROM platform_audit_events "
                + "WHERE action_code = 'SSO_LOGIN_FAILED' AND organisation_id = ?", org.id().toString());
    }

    @Test
    void idpErrorResponseIsA401() throws Exception {
        Org org = createOrganisation("ACTIVE");
        configureSso(org, true, false);
        String state = start(org);
        Callback result = callback(state, null, "access_denied");
        assertEquals(401, result.status(), result.raw());
        assertEquals("AUTH_SSO_FAILED", result.body().get("code").asText());
    }

    @Test
    void unknownOrganisationAndDisabledConfigAreNeutral404() throws Exception {
        HttpResponse<String> unknown = get("/api/v1/auth/sso/no-such-org-" + run + "/login");
        assertEquals(404, unknown.statusCode(), unknown.body());

        Org org = createOrganisation("ACTIVE");
        configureSso(org, false, false);
        HttpResponse<String> disabled = get("/api/v1/auth/sso/" + org.slug() + "/login");
        assertEquals(404, disabled.statusCode(), disabled.body());
        assertEquals("SSO_NOT_CONFIGURED",
                objectMapper.readTree(disabled.body()).get("code").asText());
    }

    @Test
    void disabledOrganisationIs403() throws Exception {
        // organisations.status is ACTIVE|DISABLED (V161); a suspended org is DISABLED.
        Org org = createOrganisation("DISABLED");
        configureSso(org, true, false);
        HttpResponse<String> response = get("/api/v1/auth/sso/" + org.slug() + "/login");
        assertEquals(403, response.statusCode(), response.body());
        assertEquals("ORG_SUSPENDED", objectMapper.readTree(response.body()).get("code").asText());
    }

    @Test
    void authorisationRedirectIsNoStoreAndHidesTheRawState() throws Exception {
        Org org = createOrganisation("ACTIVE");
        configureSso(org, true, false);
        HttpResponse<String> response = get("/api/v1/auth/sso/" + org.slug() + "/login");
        assertEquals(302, response.statusCode());
        assertEquals("no-store", response.headers().firstValue("Cache-Control").orElse(""));
        String state = queryParams(URI.create(
                response.headers().firstValue("Location").orElseThrow())).get("state");
        // At rest only the SHA-256 hash; the raw state never appears in the DB.
        assertEquals(0, count("SELECT COUNT(*) FROM sso_login_states WHERE state_hash = ?",
                state.getBytes(StandardCharsets.UTF_8)));
        assertEquals(1, count("SELECT COUNT(*) FROM sso_login_states "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', '')) AND nonce IS NOT NULL",
                org.id().toString()));
        assertNotEquals(state, jdbc.queryForObject("SELECT HEX(state_hash) FROM sso_login_states "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", String.class,
                org.id().toString()));
    }

    @Test
    void callbackWithoutStateIs401() throws Exception {
        HttpResponse<String> response = get("/api/v1/auth/sso/callback?code=" + CODE);
        assertEquals(401, response.statusCode(), response.body());
        assertEquals("AUTH_SSO_STATE_INVALID",
                objectMapper.readTree(response.body()).get("code").asText());
        assertNull(response.headers().firstValue("Location").orElse(null));
    }
}
