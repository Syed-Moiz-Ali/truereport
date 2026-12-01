package com.truereport.media;

import javax.imageio.ImageIO;
import java.io.ByteArrayInputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Server-side content sniffing for uploaded evidence (remediation QD-1).
 *
 * <p>Declaring {@code image/jpeg} while sending HTML/SVG/script bytes used to
 * pass validation (only size and SHA-256 were checked) and the bytes were
 * stored and served back with the declared MIME. Every upload is now checked:
 * magic bytes must match the declared type, and JPEG/PNG payloads must
 * actually decode as images. HEIC/HEIF/WebP and video containers are verified
 * by magic bytes only (no server decoder is guaranteed for them); script and
 * markup payloads never have image/video magic and are rejected outright.
 */
public final class EvidenceContentInspector {

    private EvidenceContentInspector() {
    }

    public enum Kind {
        PHOTO, VIDEO, DOCUMENT
    }

    /**
     * @return human-readable rejection reasons; empty when the content is acceptable.
     */
    public static List<String> inspect(Kind kind, String mime, byte[] content) {
        List<String> problems = new ArrayList<>();
        if (content == null || content.length == 0) {
            problems.add("content is empty");
            return problems;
        }
        String normalized = mime == null ? "" : mime.trim().toLowerCase(Locale.ROOT);
        if (looksLikeMarkupOrScript(content)) {
            problems.add("content is markup or script, not " + normalized);
            return problems;
        }
        switch (kind) {
            case PHOTO -> checkImage(normalized, content, problems, false);
            case VIDEO -> checkVideo(normalized, content, problems);
            case DOCUMENT -> {
                if (normalized.equals("application/pdf")) {
                    if (!startsWith(content, "%PDF-".getBytes(StandardCharsets.US_ASCII))) {
                        problems.add("content is not a PDF document");
                    }
                } else {
                    checkImage(normalized, content, problems, true);
                }
            }
        }
        return problems;
    }

    private static void checkImage(String mime, byte[] content, List<String> problems,
                                   boolean document) {
        boolean magicOk = switch (mime) {
            case "image/jpeg" -> startsWith(content, new byte[]{(byte) 0xFF, (byte) 0xD8, (byte) 0xFF});
            case "image/png" -> startsWith(content,
                    new byte[]{(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A});
            case "image/heic", "image/heif" -> hasBrandAt(content, 4, "ftyp")
                    && (hasBrandAt(content, 8, "heic") || hasBrandAt(content, 8, "heix")
                    || hasBrandAt(content, 8, "hevc") || hasBrandAt(content, 8, "hevx")
                    || hasBrandAt(content, 8, "mif1") || hasBrandAt(content, 8, "msf1"));
            case "image/webp" -> startsWith(content, "RIFF".getBytes(StandardCharsets.US_ASCII))
                    && hasBrandAt(content, 8, "WEBP");
            default -> false;
        };
        if (!magicOk) {
            problems.add("content does not match declared type " + mime);
            return;
        }
        // JPEG and PNG always decode with the JDK; a truncated or forged file
        // that happens to start with magic bytes is caught here.
        if ((mime.equals("image/jpeg") || mime.equals("image/png")) && !document) {
            try {
                if (ImageIO.read(new ByteArrayInputStream(content)) == null) {
                    problems.add("content cannot be decoded as " + mime);
                }
            } catch (Exception exception) {
                problems.add("content cannot be decoded as " + mime);
            }
        }
    }

    private static void checkVideo(String mime, byte[] content, List<String> problems) {
        boolean magicOk = switch (mime) {
            case "video/mp4", "video/quicktime" -> hasBrandAt(content, 4, "ftyp");
            case "video/webm" -> startsWith(content,
                    new byte[]{0x1A, 0x45, (byte) 0xDF, (byte) 0xA3});
            default -> false;
        };
        if (!magicOk) {
            problems.add("content does not match declared type " + mime);
        }
    }

    private static boolean looksLikeMarkupOrScript(byte[] content) {
        int start = 0;
        while (start < content.length && (content[start] == ' ' || content[start] == '\t'
                || content[start] == '\n' || content[start] == '\r' || content[start] == 0)) {
            start++;
        }
        // UTF-8 BOM.
        if (content.length - start >= 3 && (content[start] & 0xFF) == 0xEF
                && (content[start + 1] & 0xFF) == 0xBB && (content[start + 2] & 0xFF) == 0xBF) {
            start += 3;
        }
        int head = Math.min(content.length, start + 256);
        String snippet = new String(content, start, Math.max(0, head - start), StandardCharsets.UTF_8)
                .toLowerCase(Locale.ROOT).trim();
        return snippet.startsWith("<html") || snippet.startsWith("<!doctype html")
                || snippet.startsWith("<svg") || snippet.startsWith("<?xml")
                || snippet.startsWith("<script") || snippet.contains("<script");
    }

    private static boolean startsWith(byte[] content, byte[] prefix) {
        if (content.length < prefix.length) {
            return false;
        }
        for (int i = 0; i < prefix.length; i++) {
            if (content[i] != prefix[i]) {
                return false;
            }
        }
        return true;
    }

    private static boolean hasBrandAt(byte[] content, int offset, String brand) {
        byte[] marker = brand.getBytes(StandardCharsets.US_ASCII);
        if (content.length < offset + marker.length) {
            return false;
        }
        for (int i = 0; i < marker.length; i++) {
            if (content[offset + i] != marker[i]) {
                return false;
            }
        }
        return true;
    }
}
