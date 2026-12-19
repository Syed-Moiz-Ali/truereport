package com.truereport.reports;

import org.junit.jupiter.api.Test;

import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * R2-02: the per-document public link is HMAC-signed over token + document id
 * + expiry, so it cannot be widened, replayed on another report or kept past
 * its TTL. All negative cases answer false - the endpoint shows no difference.
 */
class DocumentLinkSignerTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-12-20T10:00:00Z"), ZoneOffset.UTC);
    private static final String TOKEN = "tok_public_capability";
    private static final String DOCUMENT = "8f1c2a34-0000-4000-8000-000000000001";
    private static final Pattern QUERY =
            Pattern.compile("expires=(\\d+)&sig=([A-Za-z0-9_-]+)");

    private static DocumentLinkSigner signer(String secret) {
        return new DocumentLinkSigner(
                secret,
                Duration.ofMinutes(15),
                new SecretKeySpec(
                        "test-root-key-material-0123456789".getBytes(StandardCharsets.UTF_8),
                        "HmacSHA256"),
                CLOCK);
    }

    private record Link(long expires, String sig) {
    }

    private static Link parse(String path) {
        Matcher matcher = QUERY.matcher(path);
        assertTrue(matcher.find(), path);
        return new Link(Long.parseLong(matcher.group(1)), matcher.group(2));
    }

    @Test
    void generatedLinkVerifiesForItsOwnDocumentAndExpiresInTheTtl() {
        DocumentLinkSigner signer = signer("");
        String path = signer.path(TOKEN, DOCUMENT);
        assertTrue(path.startsWith("/r/" + TOKEN + "/documents/" + DOCUMENT + "?"));
        Link link = parse(path);
        assertEquals(CLOCK.instant().getEpochSecond() + 900, link.expires());
        assertTrue(signer.verify(TOKEN, DOCUMENT, Long.toString(link.expires()), link.sig()));
    }

    @Test
    void signatureIsScopedToTheTokenAndTheDocument() {
        DocumentLinkSigner signer = signer("");
        Link link = parse(signer.path(TOKEN, DOCUMENT));
        String expires = Long.toString(link.expires());
        assertFalse(signer.verify("another-token", DOCUMENT, expires, link.sig()),
                "a link cannot be replayed on another public report");
        assertFalse(signer.verify(
                TOKEN, "8f1c2a34-0000-4000-8000-000000000002", expires, link.sig()),
                "a link cannot be widened to a sibling document");
        assertNotEquals(
                signer.sign(TOKEN, DOCUMENT, link.expires()),
                signer.sign(TOKEN, DOCUMENT, link.expires() + 1),
                "the expiry is part of the signed payload");
    }

    @Test
    void tamperedMalformedAndExpiredLinksAreRejected() {
        DocumentLinkSigner signer = signer("");
        Link link = parse(signer.path(TOKEN, DOCUMENT));
        String expires = Long.toString(link.expires());
        String tampered = link.sig().substring(0, link.sig().length() - 1)
                + (link.sig().endsWith("A") ? "B" : "A");
        assertFalse(signer.verify(TOKEN, DOCUMENT, expires, tampered));
        assertFalse(signer.verify(TOKEN, DOCUMENT, "not-a-number", link.sig()));
        assertFalse(signer.verify(TOKEN, DOCUMENT, null, link.sig()));
        assertFalse(signer.verify(TOKEN, DOCUMENT, expires, null));
        assertFalse(signer.verify(TOKEN, DOCUMENT, expires, ""));
        long past = CLOCK.instant().getEpochSecond() - 1;
        assertFalse(signer.verify(TOKEN, DOCUMENT, Long.toString(past),
                signer.sign(TOKEN, DOCUMENT, past)),
                "an expiry in the past is rejected even with a valid signature");
    }

    @Test
    void dedicatedSecretChangesTheSignatureButKeepsVerificationSelfConsistent() {
        DocumentLinkSigner derived = signer("");
        DocumentLinkSigner dedicated = signer("a-different-document-link-secret");
        Link link = parse(derived.path(TOKEN, DOCUMENT));
        assertTrue(derived.verify(TOKEN, DOCUMENT, Long.toString(link.expires()), link.sig()));
        assertFalse(dedicated.verify(TOKEN, DOCUMENT, Long.toString(link.expires()), link.sig()),
                "a link signed with one key never verifies with another");
        Link own = parse(dedicated.path(TOKEN, DOCUMENT));
        assertTrue(dedicated.verify(TOKEN, DOCUMENT, Long.toString(own.expires()), own.sig()));
    }

    @Test
    void nonPositiveTtlFallsBackToTheDefaultWindow() {
        DocumentLinkSigner signer = new DocumentLinkSigner(
                "",
                Duration.ZERO,
                new SecretKeySpec(new byte[32], "HmacSHA256"),
                CLOCK);
        Link link = parse(signer.path(TOKEN, DOCUMENT));
        assertEquals(CLOCK.instant().getEpochSecond() + 900, link.expires());
    }
}
