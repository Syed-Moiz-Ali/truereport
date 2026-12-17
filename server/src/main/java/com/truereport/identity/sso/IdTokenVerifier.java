package com.truereport.identity.sso;

import com.nimbusds.jose.JOSEException;
import com.nimbusds.jose.JWSVerifier;
import com.nimbusds.jose.crypto.ECDSAVerifier;
import com.nimbusds.jose.crypto.RSASSAVerifier;
import com.nimbusds.jose.jwk.ECKey;
import com.nimbusds.jose.jwk.JWK;
import com.nimbusds.jose.jwk.KeyUse;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Date;
import java.util.List;
import java.util.Set;

/**
 * M5-09: OIDC ID-token validation (OpenID Connect Core 1.0 §3.1.3.7) with the
 * JDK plus the Nimbus JOSE library that Spring Security already ships - no new
 * OIDC SDK.
 *
 * <p>Checks, in order: an asymmetric algorithm from a fixed allowlist (never
 * {@code none} or HMAC - a public JWKS key can never be used as an HMAC
 * secret), a signature by one of the provider's JWKS keys (preferring the
 * token's {@code kid}), exact issuer match with the configured issuer,
 * audience containing our client id, expiry with a small clock skew,
 * not-before/issued-at sanity, a constant-time nonce match with the value
 * stored at authorize time, a bounded subject, and a non-blank email that is
 * not explicitly unverified ({@code email_verified=false} is rejected;
 * an absent claim is accepted because it is optional in OIDC).
 */
@Component
public class IdTokenVerifier {

    /** Asymmetric JWS algorithms only; HS* and none are never acceptable. */
    private static final Set<String> ALLOWED_ALGORITHMS = Set.of(
            "RS256", "RS384", "RS512", "PS256", "PS384", "PS512",
            "ES256", "ES384", "ES512");

    public record OidcClaims(String subject, String email, String displayName) {
    }

    private final OidcProviderClient provider;
    private final SsoProperties properties;
    private final Clock clock;

    public IdTokenVerifier(OidcProviderClient provider, SsoProperties properties, Clock clock) {
        this.provider = provider;
        this.properties = properties;
        this.clock = clock;
    }

    public OidcClaims verify(String idToken, OidcDiscovery discovery, String clientId,
                             String expectedNonce) {
        SignedJWT jwt = parse(idToken);
        String algorithm = jwt.getHeader().getAlgorithm() == null
                ? null : jwt.getHeader().getAlgorithm().getName();
        if (algorithm == null || !ALLOWED_ALGORITHMS.contains(algorithm)) {
            throw new SsoTokenException("algorithm");
        }
        if (!verifySignature(jwt, discovery, algorithm)) {
            throw new SsoTokenException("signature");
        }
        JWTClaimsSet claims = claims(jwt);
        Instant now = clock.instant();
        Duration skew = properties.clockSkew();
        if (!discovery.issuer().equals(claims.getIssuer())) {
            throw new SsoTokenException("issuer");
        }
        List<String> audience = claims.getAudience();
        if (audience == null || !audience.contains(clientId)) {
            throw new SsoTokenException("audience");
        }
        if (audience.size() > 1 && !clientId.equals(stringClaim(claims, "azp"))) {
            // OIDC Core 3.1.3.7 §4: with several audiences the authorized party must be us.
            throw new SsoTokenException("azp");
        }
        Date expiry = claims.getExpirationTime();
        if (expiry == null || expiry.toInstant().plus(skew).isBefore(now)) {
            throw new SsoTokenException("expired");
        }
        Date notBefore = claims.getNotBeforeTime();
        if (notBefore != null && notBefore.toInstant().minus(skew).isAfter(now)) {
            throw new SsoTokenException("not-yet-valid");
        }
        Date issuedAt = claims.getIssueTime();
        if (issuedAt != null && issuedAt.toInstant().minus(skew).isAfter(now)) {
            throw new SsoTokenException("issued-in-future");
        }
        String subject = claims.getSubject();
        if (subject == null || subject.isBlank() || subject.length() > 190) {
            throw new SsoTokenException("subject");
        }
        String nonce = stringClaim(claims, "nonce");
        if (expectedNonce == null || nonce == null || !MessageDigest.isEqual(
                expectedNonce.getBytes(StandardCharsets.UTF_8),
                nonce.getBytes(StandardCharsets.UTF_8))) {
            throw new SsoTokenException("nonce");
        }
        String email = stringClaim(claims, "email");
        if (email == null || email.isBlank() || email.length() > 320) {
            throw new SsoTokenException("email");
        }
        if (Boolean.FALSE.equals(booleanClaim(claims, "email_verified"))) {
            throw new SsoTokenException("email-unverified");
        }
        String name = stringClaim(claims, "name");
        return new OidcClaims(subject, email.trim(), name == null ? null : name.trim());
    }

    private boolean verifySignature(SignedJWT jwt, OidcDiscovery discovery, String algorithm) {
        String keyId = jwt.getHeader().getKeyID();
        for (JWK key : provider.signingKeys(discovery.jwksUri(), keyId)) {
            if (keyId != null && !keyId.equals(key.getKeyID())) {
                continue;
            }
            JWSVerifier verifier = verifier(key, algorithm);
            if (verifier == null) {
                continue;
            }
            try {
                if (jwt.verify(verifier)) {
                    return true;
                }
            } catch (JOSEException ignored) {
                // Try the next candidate key.
            }
        }
        return false;
    }

    /** Asymmetric verifier for the key, or null when the key cannot verify this algorithm. */
    private static JWSVerifier verifier(JWK key, String algorithm) {
        if (key.getKeyUse() != null && key.getKeyUse() != KeyUse.SIGNATURE) {
            return null;
        }
        if (key.getAlgorithm() != null && !key.getAlgorithm().getName().equals(algorithm)) {
            return null;
        }
        JWK publicKey = key.toPublicJWK();
        try {
            if (publicKey instanceof RSAKey rsa) {
                return new RSASSAVerifier(rsa);
            }
            if (publicKey instanceof ECKey ec) {
                return new ECDSAVerifier(ec);
            }
        } catch (JOSEException ignored) {
            return null;
        }
        // Symmetric (oct) keys are deliberately unsupported: key-confusion defence.
        return null;
    }

    private static SignedJWT parse(String idToken) {
        if (idToken == null || idToken.isBlank()) {
            throw new SsoTokenException("missing");
        }
        try {
            return SignedJWT.parse(idToken);
        } catch (java.text.ParseException exception) {
            throw new SsoTokenException("malformed", exception);
        }
    }

    private static JWTClaimsSet claims(SignedJWT jwt) {
        try {
            return jwt.getJWTClaimsSet();
        } catch (java.text.ParseException exception) {
            throw new SsoTokenException("malformed", exception);
        }
    }

    private static String stringClaim(JWTClaimsSet claims, String name) {
        try {
            return claims.getStringClaim(name);
        } catch (java.text.ParseException exception) {
            return null;
        }
    }

    private static Boolean booleanClaim(JWTClaimsSet claims, String name) {
        Object value = claims.getClaim(name);
        if (value instanceof Boolean flag) {
            return flag;
        }
        if (value instanceof String text) {
            return Boolean.parseBoolean(text);
        }
        return null;
    }
}
