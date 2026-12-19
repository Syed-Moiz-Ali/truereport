package com.truereport.reports;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.time.Clock;
import java.time.Duration;
import java.util.Base64;

/**
 * R2-02: signs the short-lived, single-document links the public report page
 * exposes for customer-shared DOCUMENT evidence.
 *
 * <p>The signature is HMAC-SHA256 over the public link token, the evidence id
 * and the expiry, so a link cannot be replayed on another report, widened to a
 * sibling document or kept past its TTL. The key is env-provided
 * ({@code PUBLIC_DOCUMENT_LINK_SECRET}); when that is blank a purpose-derived
 * key from the always-required JWT secret is used, so no deployment needs a
 * new mandatory secret.
 */
@Service
public class DocumentLinkSigner {

    /** Domain separation: the same root key must never sign two purposes. */
    static final String PURPOSE = "public-document-link-v1";

    private final SecretKeySpec key;
    private final Duration ttl;
    private final Clock clock;

    public DocumentLinkSigner(
            @Value("${truereport.report.document-link-secret:}") String secret,
            @Value("${truereport.report.document-link-ttl:PT15M}") Duration ttl,
            SecretKeySpec jwtSecretKey,
            Clock clock) {
        byte[] root = secret == null || secret.isBlank()
                ? jwtSecretKey.getEncoded()
                : secret.getBytes(StandardCharsets.UTF_8);
        this.key = new SecretKeySpec(derive(root), "HmacSHA256");
        this.ttl = ttl == null || ttl.isNegative() || ttl.isZero() ? Duration.ofMinutes(15) : ttl;
        this.clock = clock;
    }

    /** Path (relative to the public origin) of one signed document link. */
    public String path(String token, String documentId) {
        long expires = clock.instant().getEpochSecond() + ttl.toSeconds();
        return "/r/" + token + "/documents/" + documentId
                + "?expires=" + expires + "&sig=" + sign(token, documentId, expires);
    }

    /**
     * Verifies a presented signature. Missing, malformed, expired or tampered
     * values all answer {@code false} - the endpoint stays indistinguishable
     * from an unknown document.
     */
    public boolean verify(String token, String documentId, String expires, String signature) {
        if (token == null || documentId == null || expires == null || signature == null
                || expires.isBlank() || signature.isBlank()) {
            return false;
        }
        long expiry;
        try {
            expiry = Long.parseLong(expires.trim());
        } catch (NumberFormatException exception) {
            return false;
        }
        if (expiry <= clock.instant().getEpochSecond()) {
            return false;
        }
        byte[] expected = sign(token, documentId, expiry).getBytes(StandardCharsets.US_ASCII);
        byte[] provided = signature.getBytes(StandardCharsets.US_ASCII);
        return MessageDigest.isEqual(expected, provided);
    }

    String sign(String token, String documentId, long expires) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(key);
            byte[] digest = mac.doFinal(
                    payload(token, documentId, expires).getBytes(StandardCharsets.UTF_8));
            return Base64.getUrlEncoder().withoutPadding().encodeToString(digest);
        } catch (GeneralSecurityException exception) {
            throw new IllegalStateException("HMAC-SHA256 is unavailable", exception);
        }
    }

    private static String payload(String token, String documentId, long expires) {
        return PURPOSE + "\n" + token + "\n" + documentId + "\n" + expires;
    }

    private static byte[] derive(byte[] root) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(root, "HmacSHA256"));
            return mac.doFinal(PURPOSE.getBytes(StandardCharsets.UTF_8));
        } catch (GeneralSecurityException exception) {
            throw new IllegalStateException("HMAC-SHA256 is unavailable", exception);
        }
    }
}
