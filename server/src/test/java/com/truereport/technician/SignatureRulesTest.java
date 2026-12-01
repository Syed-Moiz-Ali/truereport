package com.truereport.technician;

import org.junit.jupiter.api.Test;

import java.util.Base64;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QD-2: signer-side input laxity is closed — short names, wrong MIME and
 * non-image payloads are rejected with field errors.
 */
class SignatureRulesTest {

    private static String b64(byte[] bytes) {
        return Base64.getEncoder().encodeToString(bytes);
    }

    @Test
    void validPngPasses() {
        var violations = SignatureRules.checkRequest(
                "QA Technician", "D1", "image/png", b64(new byte[]{1, 2, 3}));
        assertTrue(violations.isEmpty());
    }

    @Test
    void mimeIsAllowlisted() {
        var violations = SignatureRules.checkRequest(
                "QA Technician", "D1", "text/plain", b64(new byte[]{1}));
        assertTrue(violations.stream().anyMatch(v -> v.code().equals("MIME_NOT_ALLOWED")));
    }

    @Test
    void singleCharNameIsRejected() {
        var violations = SignatureRules.checkRequest(
                "X", "D1", "image/png", b64(new byte[]{1}));
        assertTrue(violations.stream().anyMatch(v -> v.code().equals("NAME_TOO_SHORT")));
        assertTrue(SignatureRules.checkRequest(
                "Li", "D1", "image/png", b64(new byte[]{1})).isEmpty());
    }

    @Test
    void blanksAreRequired() {
        var violations = SignatureRules.checkRequest("", "", "image/png", "");
        assertTrue(violations.stream().anyMatch(v ->
                v.field().equals("signerName") && v.code().equals("REQUIRED")));
        assertTrue(violations.stream().anyMatch(v ->
                v.field().equals("deviceId") && v.code().equals("REQUIRED")));
        assertTrue(violations.stream().anyMatch(v ->
                v.field().equals("signatureBase64") && v.code().equals("REQUIRED")));
    }

    @Test
    void invalidBase64IsRejected() {
        var decoded = SignatureRules.decode("!!!not-base64!!!");
        assertInstanceOf(SignatureRules.Decoded.Rejected.class, decoded);
        assertEquals("BASE64_INVALID", ((SignatureRules.Decoded.Rejected) decoded).code());
    }

    @Test
    void emptyAndOversizePayloadsAreRejected() {
        assertInstanceOf(SignatureRules.Decoded.Rejected.class,
                SignatureRules.decode(b64(new byte[0])));
        assertInstanceOf(SignatureRules.Decoded.Rejected.class,
                SignatureRules.decode(b64(new byte[(int) SignatureRules.MAX_BYTES + 1])));
    }

    @Test
    void garbageBytesDecodeButAreNotImages() throws Exception {
        // "abc" base64 from the Phase D probe: valid base64, not an image.
        var decoded = SignatureRules.decode("YWJj");
        assertInstanceOf(SignatureRules.Decoded.Ok.class, decoded);
        byte[] bytes = ((SignatureRules.Decoded.Ok) decoded).bytes();
        assertNull(javax.imageio.ImageIO.read(new java.io.ByteArrayInputStream(bytes)),
                "service layer must reject this with IMAGE_INVALID");
    }

    @Test
    void realPngDecodes() throws Exception {
        java.awt.image.BufferedImage image =
                new java.awt.image.BufferedImage(8, 8, java.awt.image.BufferedImage.TYPE_INT_RGB);
        java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream();
        javax.imageio.ImageIO.write(image, "png", out);
        var decoded = SignatureRules.decode(
                Base64.getEncoder().encodeToString(out.toByteArray()));
        assertInstanceOf(SignatureRules.Decoded.Ok.class, decoded);
        assertNotNull(javax.imageio.ImageIO.read(new java.io.ByteArrayInputStream(
                ((SignatureRules.Decoded.Ok) decoded).bytes())));
    }
}
