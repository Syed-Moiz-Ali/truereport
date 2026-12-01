package com.truereport.media;

import org.junit.jupiter.api.Test;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.List;
import javax.imageio.ImageIO;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QD-1: spoofed uploads are rejected — HTML/SVG served as image/*,
 * truncated images, oversized declarations are still handled at init.
 */
class EvidenceContentInspectorTest {

    private static byte[] realPng() throws Exception {
        BufferedImage image = new BufferedImage(8, 8, BufferedImage.TYPE_INT_RGB);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(image, "png", out);
        return out.toByteArray();
    }

    private static byte[] realJpeg() throws Exception {
        BufferedImage image = new BufferedImage(640, 480, BufferedImage.TYPE_INT_RGB);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(image, "jpg", out);
        return out.toByteArray();
    }

    @Test
    void htmlDeclaredAsJpegIsRejected() {
        byte[] html = "<html><body><script>alert(1)</script></body></html>"
                .getBytes(StandardCharsets.UTF_8);
        List<String> problems = EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.PHOTO, "image/jpeg", html);
        assertFalse(problems.isEmpty());
    }

    @Test
    void svgDeclaredAsPngIsRejected() {
        byte[] svg = ("<svg xmlns=\"http://www.w3.org/2000/svg\""
                + " onload=\"alert(1)\"><rect width=\"10\" height=\"10\"/></svg>")
                .getBytes(StandardCharsets.UTF_8);
        List<String> problems = EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.PHOTO, "image/png", svg);
        assertFalse(problems.isEmpty());
    }

    @Test
    void pngBytesDeclaredAsJpegAreRejected() {
        byte[] header = new byte[]{(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
                0x00, 0x01, 0x02, 0x03};
        assertFalse(EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.PHOTO, "image/jpeg", header).isEmpty());
    }

    @Test
    void truncatedJpegIsRejected() throws Exception {
        byte[] jpeg = realJpeg();
        byte[] truncated = new byte[200];
        System.arraycopy(jpeg, 0, truncated, 0, 200);
        assertFalse(EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.PHOTO, "image/jpeg", truncated).isEmpty());
    }

    @Test
    void realJpegAndPngPass() throws Exception {
        assertTrue(EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.PHOTO, "image/jpeg", realJpeg()).isEmpty());
        assertTrue(EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.PHOTO, "image/png", realPng()).isEmpty());
    }

    @Test
    void realPdfPassesButHtmlAsPdfFails() {
        byte[] pdf = "%PDF-1.7\n1 0 obj\n".getBytes(StandardCharsets.US_ASCII);
        assertTrue(EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.DOCUMENT, "application/pdf", pdf).isEmpty());
        byte[] html = "<html></html>".getBytes(StandardCharsets.UTF_8);
        assertFalse(EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.DOCUMENT, "application/pdf", html).isEmpty());
    }

    @Test
    void mp4MagicPassesButTextFails() {
        byte[] mp4 = new byte[]{0x00, 0x00, 0x00, 0x18, 'f', 't', 'y', 'p',
                'i', 's', 'o', 'm', 0x00, 0x00, 0x00, 0x01};
        assertTrue(EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.VIDEO, "video/mp4", mp4).isEmpty());
        byte[] text = "not a video".getBytes(StandardCharsets.UTF_8);
        assertFalse(EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.VIDEO, "video/mp4", text).isEmpty());
    }

    @Test
    void emptyContentIsRejected() {
        assertFalse(EvidenceContentInspector.inspect(
                EvidenceContentInspector.Kind.PHOTO, "image/jpeg", new byte[0]).isEmpty());
    }
}
