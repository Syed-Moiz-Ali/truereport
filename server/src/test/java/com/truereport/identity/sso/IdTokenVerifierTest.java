package com.truereport.identity.sso;

import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jose.crypto.RSASSASigner;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Date;
import java.util.List;
import java.util.function.Consumer;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * M5-09: ID-token validation is fail-closed - wrong algorithm, signature,
 * issuer, audience, expiry or nonce is rejected, and an explicit
 * email_verified=false blocks the login while an absent claim (optional in
 * OIDC) is accepted.
 */
class IdTokenVerifierTest {

    private static final String CLIENT_ID = "tr-client";
    private static final String ISSUER = "https://idp.example.com";
    private static final String NONCE = "nonce-1";
    private static final Instant NOW = Instant.parse("2026-12-18T10:00:00Z");

    private RSAKey signingKey;
    private IdTokenVerifier verifier;

    private final OidcDiscovery discovery =
            new OidcDiscovery(ISSUER, ISSUER + "/authorize", ISSUER + "/token", ISSUER + "/jwks");

    @BeforeEach
    void setUp() throws Exception {
        signingKey = new RSAKeyGenerator(2048).keyID("kid-1").generate();
        OidcProviderClient provider = Mockito.mock(OidcProviderClient.class);
        Mockito.when(provider.signingKeys(Mockito.anyString(), Mockito.any()))
                .thenReturn(List.of(signingKey.toPublicJWK()));
        SsoProperties properties = new SsoProperties("", Duration.ofMinutes(10), Duration.ofHours(1),
                Duration.ofHours(1), Duration.ofSeconds(60), false, 1000, 1000);
        verifier = new IdTokenVerifier(provider, properties,
                Clock.fixed(NOW, ZoneOffset.UTC));
    }

    private String token(Consumer<JWTClaimsSet.Builder> customiser) throws Exception {
        JWTClaimsSet.Builder claims = new JWTClaimsSet.Builder()
                .issuer(ISSUER)
                .audience(CLIENT_ID)
                .subject("subject-1")
                .claim("email", "user@example.com")
                .claim("email_verified", true)
                .claim("nonce", NONCE)
                .issueTime(Date.from(NOW.minusSeconds(5)))
                .expirationTime(Date.from(NOW.plusSeconds(300)));
        customiser.accept(claims);
        SignedJWT jwt = new SignedJWT(
                new JWSHeader.Builder(JWSAlgorithm.RS256).keyID("kid-1").build(), claims.build());
        jwt.sign(new RSASSASigner(signingKey));
        return jwt.serialize();
    }

    @Test
    void validTokenReturnsClaims() throws Exception {
        IdTokenVerifier.OidcClaims claims = verifier.verify(
                token(builder -> builder.claim("name", "Ada Lovelace")), discovery, CLIENT_ID, NONCE);
        assertEquals("subject-1", claims.subject());
        assertEquals("user@example.com", claims.email());
        assertEquals("Ada Lovelace", claims.displayName());
    }

    @Test
    void absentEmailVerifiedIsAcceptedButExplicitFalseIsRejected() throws Exception {
        SignedJWT withoutClaim = new SignedJWT(new JWSHeader.Builder(JWSAlgorithm.RS256)
                .keyID("kid-1").build(), new JWTClaimsSet.Builder()
                .issuer(ISSUER).audience(CLIENT_ID).subject("s").claim("email", "a@b.c")
                .claim("nonce", NONCE).issueTime(Date.from(NOW.minusSeconds(5)))
                .expirationTime(Date.from(NOW.plusSeconds(300))).build());
        withoutClaim.sign(new RSASSASigner(signingKey));
        assertEquals("s", verifier.verify(withoutClaim.serialize(), discovery, CLIENT_ID, NONCE)
                .subject());

        assertReason("email-unverified", token(builder -> builder.claim("email_verified", false)));
    }

    @Test
    void wrongIssuerAudienceNonceExpiryAndSignatureAreRejected() throws Exception {
        assertReason("issuer", token(builder -> builder.issuer("https://evil.example.com")));
        assertReason("audience", token(builder -> builder.audience("other-client")));
        assertReason("nonce", token(builder -> builder.claim("nonce", "other-nonce")));
        assertReason("expired", token(builder ->
                builder.expirationTime(Date.from(NOW.minusSeconds(3600)))));
        assertReason("not-yet-valid", token(builder ->
                builder.notBeforeTime(Date.from(NOW.plusSeconds(3600)))));
        RSAKey other = new RSAKeyGenerator(2048).keyID("kid-1").generate();
        SignedJWT forged = new SignedJWT(new JWSHeader.Builder(JWSAlgorithm.RS256)
                .keyID("kid-1").build(), new JWTClaimsSet.Builder()
                .issuer(ISSUER).audience(CLIENT_ID).subject("s").claim("email", "a@b.c")
                .claim("nonce", NONCE).issueTime(Date.from(NOW.minusSeconds(5)))
                .expirationTime(Date.from(NOW.plusSeconds(300))).build());
        forged.sign(new RSASSASigner(other));
        assertReason("signature", forged.serialize());
    }

    @Test
    void hmacAlgorithmIsRejectedEvenWhenItVerifies() throws Exception {
        byte[] secret = "01234567890123456789012345678901".getBytes(java.nio.charset.StandardCharsets.UTF_8);
        SignedJWT jwt = new SignedJWT(new JWSHeader(JWSAlgorithm.HS256), new JWTClaimsSet.Builder()
                .issuer(ISSUER).audience(CLIENT_ID).subject("s").claim("email", "a@b.c")
                .claim("nonce", NONCE).issueTime(Date.from(NOW.minusSeconds(5)))
                .expirationTime(Date.from(NOW.plusSeconds(300))).build());
        jwt.sign(new MACSigner(secret));
        assertReason("algorithm", jwt.serialize());
    }

    @Test
    void multipleAudiencesRequireUsAsAuthorizedParty() throws Exception {
        assertReason("azp", token(builder -> builder.audience(List.of(CLIENT_ID, "another-client"))));
        IdTokenVerifier.OidcClaims claims = verifier.verify(token(builder -> builder
                .audience(List.of(CLIENT_ID, "another-client")).claim("azp", CLIENT_ID)),
                discovery, CLIENT_ID, NONCE);
        assertEquals("subject-1", claims.subject());
    }

    @Test
    void missingEmailAndMalformedTokenAreRejected() throws Exception {
        assertReason("email", token(builder -> builder.claim("email", null)));
        assertReason("malformed", "not-a-jwt");
    }

    private void assertReason(String expected, String idToken) {
        SsoTokenException exception = assertThrows(SsoTokenException.class,
                () -> verifier.verify(idToken, discovery, CLIENT_ID, NONCE));
        assertEquals(expected, exception.reason());
    }
}
