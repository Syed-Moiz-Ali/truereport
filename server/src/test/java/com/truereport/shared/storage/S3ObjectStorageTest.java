package com.truereport.shared.storage;

import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.concurrent.Executors;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (storage): S3ObjectStorage against a stub S3 HTTP endpoint —
 * constructor guards, bucket ensure on create, put (checksum metadata +
 * SSE variants), get (checksum match/mismatch/absent), presigned URLs,
 * delete, and key validation. No cloud credentials or network involved.
 */
class S3ObjectStorageTest {

    private record Seen(String method, String path, String sse, String sseKmsKey) {
    }

    private HttpServer server;
    private final List<Seen> seen = new ArrayList<>();
    private volatile byte[] getBody = new byte[0];
    private volatile String getSha256Meta;

    @BeforeEach
    void start() throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            synchronized (seen) {
                seen.add(new Seen(
                        exchange.getRequestMethod(),
                        exchange.getRequestURI().getPath(),
                        exchange.getRequestHeaders().getFirst("x-amz-server-side-encryption"),
                        exchange.getRequestHeaders().getFirst("x-amz-server-side-encryption-aws-kms-key-id")));
            }
            exchange.getRequestBody().readAllBytes();
            try {
                switch (exchange.getRequestMethod()) {
                    case "HEAD" -> exchange.sendResponseHeaders(200, -1);
                    case "PUT" -> {
                        // Bucket create has no key suffix beyond /bucket; object put has /bucket/key.
                        exchange.getResponseHeaders().set("ETag", "\"stub\"");
                        exchange.sendResponseHeaders(200, 0);
                    }
                    case "GET" -> {
                        if (getSha256Meta != null) {
                            exchange.getResponseHeaders().set("x-amz-meta-sha256", getSha256Meta);
                        }
                        exchange.sendResponseHeaders(200, getBody.length);
                        exchange.getResponseBody().write(getBody);
                    }
                    case "DELETE" -> exchange.sendResponseHeaders(204, -1);
                    default -> exchange.sendResponseHeaders(405, -1);
                }
            } finally {
                exchange.close();
            }
        });
        server.setExecutor(Executors.newCachedThreadPool());
        server.start();
    }

    @AfterEach
    void stop() {
        if (server != null) {
            server.stop(0);
        }
    }

    private String endpoint() {
        return "http://127.0.0.1:" + server.getAddress().getPort();
    }

    private S3ObjectStorage storage(boolean createBucket, String sse, String kmsKeyId) {
        return new S3ObjectStorage(endpoint(), "us-east-1", "fixture-bucket",
                "test-access", "test-secret", true, createBucket, sse, kmsKeyId);
    }

    private static String sha256(byte[] content) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(content));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    @Test
    void constructorGuardsRequireBucketAndCredentials() {
        assertThrows(IllegalStateException.class, () -> new S3ObjectStorage(
                endpoint(), "us-east-1", " ", "a", "b", true, false, "", ""));
        assertThrows(IllegalStateException.class, () -> new S3ObjectStorage(
                endpoint(), "us-east-1", "bucket", "", "b", true, false, "", ""));
        assertThrows(IllegalStateException.class, () -> new S3ObjectStorage(
                endpoint(), "us-east-1", "bucket", "a", null, true, false, "", ""));
    }

    @Test
    void createBucketIssuesHeadThenOperationsWork() {
        S3ObjectStorage storage = storage(true, "", "");
        byte[] content = "hello s3".getBytes(StandardCharsets.UTF_8);
        storage.put("docs/report.txt", content, "text/plain");

        synchronized (seen) {
            assertEquals("HEAD", seen.get(0).method(), "create-bucket probes with HEAD first");
            assertTrue(seen.stream().anyMatch(s -> "PUT".equals(s.method())
                    && s.path().contains("docs/report.txt")), seen.toString());
        }

        getBody = content;
        getSha256Meta = sha256(content);
        assertArrayEquals(content, storage.get("docs/report.txt"));

        storage.delete("docs/report.txt");
        synchronized (seen) {
            assertTrue(seen.stream().anyMatch(s -> "DELETE".equals(s.method())));
        }
        storage.close();
    }

    @Test
    void getVerifiesChecksumMetadataWhenPresent() {
        S3ObjectStorage storage = storage(false, "", "");
        getBody = "payload".getBytes(StandardCharsets.UTF_8);
        getSha256Meta = "0".repeat(64);
        IllegalStateException mismatch = assertThrows(IllegalStateException.class,
                () -> storage.get("docs/report.txt"));
        assertTrue(mismatch.getMessage().contains("checksum mismatch"), mismatch.getMessage());

        getSha256Meta = null;
        assertArrayEquals(getBody, storage.get("docs/report.txt"),
                "absent checksum metadata returns content unverified");
        storage.close();
    }

    @Test
    void encryptionVariantsReachTheRequest() {
        byte[] content = "x".getBytes(StandardCharsets.UTF_8);

        S3ObjectStorage aes = storage(false, "AES256", "");
        aes.put("k1", content, "text/plain");
        synchronized (seen) {
            Seen last = seen.get(seen.size() - 1);
            assertEquals("AES256", last.sse());
        }
        aes.close();

        S3ObjectStorage kms = storage(false, "aws:kms", "key-123");
        kms.put("k2", content, "text/plain");
        synchronized (seen) {
            Seen last = seen.get(seen.size() - 1);
            assertEquals("aws:kms", last.sse());
            assertEquals("key-123", last.sseKmsKey());
        }
        kms.close();

        S3ObjectStorage kmsMissingKey = storage(false, "kms", "");
        assertThrows(IllegalStateException.class, () -> kmsMissingKey.put("k3", content, "text/plain"));
        kmsMissingKey.close();

        S3ObjectStorage unsupported = storage(false, "rot13", "");
        assertThrows(IllegalStateException.class, () -> unsupported.put("k4", content, "text/plain"));
        unsupported.close();

        S3ObjectStorage noSse = storage(false, "none", "");
        noSse.put("k5", content, "text/plain");
        synchronized (seen) {
            Seen last = seen.get(seen.size() - 1);
            assertEquals(null, last.sse(), "\"none\" sends no encryption header");
        }
        noSse.close();
    }

    @Test
    void presignedUrlsAreLocallySigned() {
        S3ObjectStorage storage = storage(false, "", "");
        URI get = storage.presignedGet("docs/report.txt", Duration.ofMinutes(15));
        assertTrue(get.toString().contains("fixture-bucket"), get.toString());
        assertTrue(get.toString().contains("docs/report.txt"), get.toString());
        assertTrue(get.toString().contains("X-Amz-Expires=900"), get.toString());
        assertTrue(get.toString().contains("X-Amz-Signature="), get.toString());

        URI put = storage.presignedPut("docs/upload.txt", Duration.ofMinutes(15), "text/plain");
        assertTrue(put.toString().contains("docs/upload.txt"), put.toString());
        assertTrue(put.toString().contains("X-Amz-Signature="), put.toString());
        storage.close();
    }

    @Test
    void invalidKeysRejectedBeforeAnyHttpCall() {
        S3ObjectStorage storage = storage(false, "", "");
        byte[] content = "x".getBytes(StandardCharsets.UTF_8);
        for (String bad : new String[]{null, "", "  ", "/absolute", "a/../b", "a\\windows\\b"}) {
            assertThrows(IllegalArgumentException.class,
                    () -> storage.put(bad, content, "text/plain"), String.valueOf(bad));
            assertThrows(IllegalArgumentException.class,
                    () -> storage.get(bad), String.valueOf(bad));
            assertThrows(IllegalArgumentException.class,
                    () -> storage.delete(bad), String.valueOf(bad));
            assertThrows(IllegalArgumentException.class,
                    () -> storage.presignedGet(bad, Duration.ofMinutes(1)), String.valueOf(bad));
            assertThrows(IllegalArgumentException.class,
                    () -> storage.presignedPut(bad, Duration.ofMinutes(1), "text/plain"),
                    String.valueOf(bad));
        }
        synchronized (seen) {
            assertTrue(seen.isEmpty(), "no HTTP call for invalid keys");
        }
        storage.close();
    }
}
