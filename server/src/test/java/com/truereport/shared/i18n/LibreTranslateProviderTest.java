package com.truereport.shared.i18n;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.net.InetSocketAddress;
import java.net.http.HttpClient;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (translation provider): LibreTranslateProvider against a
 * stub HTTP server — batch array/single request shapes, batch splitting,
 * array-rejection fallback to per-text calls, retryable vs non-retryable
 * status policy (429 + Retry-After, 5xx, missing-model 400 vs other 400),
 * timeouts, connection failures, and malformed/size-mismatched bodies.
 */
class LibreTranslateProviderTest {

    private record Stub(int status, String body, Map<String, String> headers, long delayMs) {
        static Stub ok(String body) {
            return new Stub(200, body, Map.of(), 0);
        }

        static Stub of(int status, String body) {
            return new Stub(status, body, Map.of(), 0);
        }
    }

    private HttpServer server;
    private final Deque<Stub> stubs = new ArrayDeque<>();
    private final List<String> requestBodies = new ArrayList<>();
    private final ObjectMapper mapper = new ObjectMapper();

    @BeforeEach
    void start() throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/translate", exchange -> {
            String body = new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
            synchronized (requestBodies) {
                requestBodies.add(body);
            }
            Stub stub = stubs.poll();
            if (stub == null) {
                stub = Stub.ok("{\"translatedText\":\"?\"}");
            }
            try {
                if (stub.delayMs() > 0) {
                    Thread.sleep(stub.delayMs());
                }
                byte[] bytes = stub.body().getBytes(StandardCharsets.UTF_8);
                stub.headers().forEach((k, v) -> exchange.getResponseHeaders().set(k, v));
                exchange.getResponseHeaders().set("Content-Type", "application/json");
                exchange.sendResponseHeaders(stub.status(), bytes.length);
                exchange.getResponseBody().write(bytes);
            } catch (Exception ignored) {
                // Client may have timed out; nothing to do.
            } finally {
                exchange.close();
            }
        });
        server.setExecutor(java.util.concurrent.Executors.newCachedThreadPool());
        server.start();
    }

    @AfterEach
    void stop() {
        if (server != null) {
            server.stop(0);
        }
    }

    private LibreTranslateProvider provider(int batchSize) {
        return provider(batchSize, "", Duration.ofSeconds(5), "text");
    }

    private LibreTranslateProvider provider(int batchSize, String apiKey, Duration timeout, String format) {
        String url = "http://127.0.0.1:" + server.getAddress().getPort() + "/";
        return new LibreTranslateProvider(url, timeout, apiKey, batchSize, format, mapper,
                HttpClient.newBuilder().connectTimeout(timeout).build());
    }

    private JsonNode lastRequest() throws Exception {
        synchronized (requestBodies) {
            return mapper.readTree(requestBodies.get(requestBodies.size() - 1));
        }
    }

    @Test
    void emptyInputsAndSingleTextShape() throws Exception {
        LibreTranslateProvider p = provider(20);
        assertTrue(p.translate(null, "en", "es").isEmpty());
        assertTrue(p.translate(List.of(), "en", "es").isEmpty());
        assertEquals("libretranslate", p.id());

        stubs.add(Stub.ok("{\"translatedText\":\"Hola\"}"));
        Map<String, String> out = p.translate(List.of("Hello"), "en", "es");
        assertEquals(Map.of("Hello", "Hola"), out);
        JsonNode sent = lastRequest();
        assertEquals("Hello", sent.get("q").asText(), "single text is sent as a bare string");
        assertEquals("en", sent.get("source").asText());
        assertEquals("es", sent.get("target").asText());
        assertEquals("text", sent.get("format").asText());
        assertTrue(sent.get("api_key") == null, "blank api key is omitted");
    }

    @Test
    void batchArrayShapeAndSplitting() throws Exception {
        stubs.add(Stub.ok("{\"translatedText\":[\"Uno\",\"Dos\"]}"));
        Map<String, String> out = provider(20).translate(List.of("One", "Two"), "en", "es");
        assertEquals("Uno", out.get("One"));
        assertEquals("Dos", out.get("Two"));
        JsonNode sent = lastRequest();
        assertTrue(sent.get("q").isArray(), "multi-text chunk is sent as an array");
        assertEquals(2, sent.get("q").size());

        // batchSize=2 over 3 texts -> one array call + one single call.
        stubs.add(Stub.ok("{\"translatedText\":[\"Uno\",\"Dos\"]}"));
        stubs.add(Stub.ok("{\"translatedText\":\"Tres\"}"));
        requestBodies.clear();
        Map<String, String> split = provider(2).translate(List.of("One", "Two", "Three"), "en", "es");
        assertEquals(3, split.size());
        assertEquals("Tres", split.get("Three"));
        synchronized (requestBodies) {
            assertEquals(2, requestBodies.size());
        }

        // batchSize clamped to at least 1.
        stubs.add(Stub.ok("{\"translatedText\":\"Uno\"}"));
        assertEquals("Uno", provider(0).translate(List.of("One"), "en", "es").get("One"));
    }

    @Test
    void arrayRejectionFallsBackToSinglesButRetryableDoesNot() throws Exception {
        stubs.add(Stub.of(400, "{\"error\":\"q must be a single string\"}"));
        stubs.add(Stub.ok("{\"translatedText\":\"Uno\"}"));
        stubs.add(Stub.ok("{\"translatedText\":\"Dos\"}"));
        Map<String, String> out = provider(20).translate(List.of("One", "Two"), "en", "es");
        assertEquals("Uno", out.get("One"));
        assertEquals("Dos", out.get("Two"));

        stubs.add(Stub.of(500, "boom"));
        TranslationProviderException retryable = assertThrows(TranslationProviderException.class,
                () -> provider(20).translate(List.of("One", "Two"), "en", "es"));
        assertTrue(retryable.retryable(), "5xx on the array call propagates as retryable");
    }

    @Test
    void statusPolicy4295xxMissingModelAndOther400() {
        stubs.add(new Stub(429, "slow down", Map.of("Retry-After", "7"), 0));
        TranslationProviderException limited = assertThrows(TranslationProviderException.class,
                () -> provider(20).translate(List.of("Hello"), "en", "es"));
        assertTrue(limited.retryable());
        assertEquals(7, limited.retryAfterSeconds());
        assertTrue(limited.getMessage().contains("429"), limited.getMessage());

        stubs.add(new Stub(429, "slow down", Map.of("Retry-After", "not-a-number"), 0));
        TranslationProviderException badHeader = assertThrows(TranslationProviderException.class,
                () -> provider(20).translate(List.of("Hello"), "en", "es"));
        assertEquals(0, badHeader.retryAfterSeconds(), "unparseable Retry-After falls back to 0");

        stubs.add(Stub.of(503, "unavailable"));
        TranslationProviderException server = assertThrows(TranslationProviderException.class,
                () -> provider(20).translate(List.of("Hello"), "en", "es"));
        assertTrue(server.retryable());
        assertTrue(server.getMessage().contains("503"), server.getMessage());

        stubs.add(Stub.of(400, "{\"error\":\"ar is not supported\"}"));
        TranslationProviderException missingModel = assertThrows(TranslationProviderException.class,
                () -> provider(20).translate(List.of("Hello"), "en", "ar"));
        assertTrue(missingModel.retryable(), "missing Argos model is retryable (ops state)");
        assertTrue(missingModel.getMessage().contains("not installed"), missingModel.getMessage());

        stubs.add(Stub.of(400, "{\"error\":\"bad request\"}"));
        TranslationProviderException rejected = assertThrows(TranslationProviderException.class,
                () -> provider(20).translate(List.of("Hello"), "en", "es"));
        assertFalse(rejected.retryable(), "ordinary 400 is non-retryable");
        assertTrue(rejected.getMessage().contains("rejected"), rejected.getMessage());
    }

    @Test
    void malformedMissingAndMismatchedBodiesAreRetryable() {
        stubs.add(Stub.ok("{\"somethingElse\":\"x\"}"));
        TranslationProviderException missing = assertThrows(TranslationProviderException.class,
                () -> provider(20).translate(List.of("Hello"), "en", "es"));
        assertTrue(missing.retryable());
        assertTrue(missing.getMessage().contains("translatedText"), missing.getMessage());

        stubs.add(Stub.ok("not json at all"));
        TranslationProviderException unparseable = assertThrows(TranslationProviderException.class,
                () -> provider(20).translate(List.of("Hello"), "en", "es"));
        assertTrue(unparseable.retryable());
        assertTrue(unparseable.getMessage().contains("Cannot parse"), unparseable.getMessage());

        stubs.add(Stub.ok("{\"translatedText\":[\"only-one\"]}"));
        TranslationProviderException mismatch = assertThrows(TranslationProviderException.class,
                () -> provider(20).translate(List.of("One", "Two"), "en", "es"));
        assertTrue(mismatch.retryable());
        assertTrue(mismatch.getMessage().contains("size mismatch"), mismatch.getMessage());
    }

    @Test
    void connectionFailureAndTimeoutAreRetryable() {
        int port = server.getAddress().getPort();
        server.stop(0);
        LibreTranslateProvider dead = new LibreTranslateProvider(
                "http://127.0.0.1:" + port, Duration.ofSeconds(2), "", 20, "text", mapper,
                HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(2)).build());
        TranslationProviderException refused = assertThrows(TranslationProviderException.class,
                () -> dead.translate(List.of("Hello"), "en", "es"));
        assertTrue(refused.retryable(), refused.getMessage());

        // Restart a slow server for the timeout case.
        try {
            server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
            server.createContext("/translate", exchange -> {
                try {
                    Thread.sleep(3000);
                    byte[] bytes = "{}".getBytes(StandardCharsets.UTF_8);
                    exchange.sendResponseHeaders(200, bytes.length);
                    exchange.getResponseBody().write(bytes);
                } catch (Exception ignored) {
                    // timed-out client
                } finally {
                    exchange.close();
                }
            });
            server.setExecutor(java.util.concurrent.Executors.newCachedThreadPool());
            server.start();
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
        LibreTranslateProvider impatient = provider(20, "", Duration.ofMillis(150), "text");
        TranslationProviderException timedOut = assertThrows(TranslationProviderException.class,
                () -> impatient.translate(List.of("Hello"), "en", "es"));
        assertTrue(timedOut.retryable());
        assertTrue(timedOut.getMessage().contains("timed out"), timedOut.getMessage());
    }

    @Test
    void apiKeySentWhenConfiguredAndBlankFormatDefaults() throws Exception {
        stubs.add(Stub.ok("{\"translatedText\":\"Hola\"}"));
        provider(20, "secret-key-1", Duration.ofSeconds(5), "  ")
                .translate(List.of("Hello"), "en", "es");
        JsonNode sent = lastRequest();
        assertEquals("secret-key-1", sent.get("api_key").asText());
        assertEquals("text", sent.get("format").asText(), "blank format defaults to text");
    }
}
