package com.truereport.shared.error;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-08: the minimal Sentry-compatible envelope sender. Hermetic - a local
 * {@link HttpServer} plays the Sentry/GlitchTip backend. Pins the DSN -> envelope
 * endpoint mapping, the envelope shape (header, item, event JSON), the auth
 * header, PII-free payloads and the blank-DSN disabled path.
 */
class SentryEnvelopeSenderTest {

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private HttpServer server;
    private final AtomicReference<String> receivedBody = new AtomicReference<>();
    private final AtomicReference<String> receivedAuth = new AtomicReference<>();
    private final AtomicReference<String> receivedPath = new AtomicReference<>();
    private CountDownLatch received;

    @BeforeEach
    void startServer() throws Exception {
        received = new CountDownLatch(1);
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            receivedPath.set(exchange.getRequestURI().getPath());
            receivedAuth.set(exchange.getRequestHeaders().getFirst("X-Sentry-Auth"));
            receivedBody.set(new String(exchange.getRequestBody().readAllBytes(),
                    StandardCharsets.UTF_8));
            exchange.sendResponseHeaders(200, -1);
            exchange.close();
            received.countDown();
        });
        server.start();
    }

    @AfterEach
    void stopServer() {
        server.stop(0);
    }

    private String dsn() {
        return "http://public_key@127.0.0.1:" + server.getAddress().getPort() + "/prefix/42";
    }

    private ErrorTrackingService.ErrorContext context() {
        return new ErrorTrackingService.ErrorContext("INTERNAL_ERROR", 500,
                "/api/v1/workshop/jobs/{id}", "request-1", "11111111-1111-1111-1111-111111111111");
    }

    @Test
    void parsesDsnIntoEnvelopeEndpointWithoutTheKey() {
        SentryEnvelopeSender.Dsn parsed = SentryEnvelopeSender.parse(dsn());
        assertNotNull(parsed);
        assertEquals("http://127.0.0.1:" + server.getAddress().getPort() + "/prefix/api/42/envelope/",
                parsed.endpoint().toString());
        assertEquals("public_key", parsed.publicKey());
        assertEquals("42", parsed.projectId());
        assertFalse(parsed.endpoint().toString().contains("public_key"),
                "the public key never appears in the endpoint URL");
        assertNull(SentryEnvelopeSender.parse("  "), "blank DSN disables the sender");
    }

    @Test
    void rejectsMalformedDsn() {
        for (String bad : new String[]{"ftp://key@host/1", "http://host/1", "http://key@host/", "nonsense"}) {
            boolean rejected = false;
            try {
                SentryEnvelopeSender.parse(bad);
            } catch (IllegalArgumentException expected) {
                rejected = true;
            }
            assertTrue(rejected, "must reject " + bad);
        }
    }

    @Test
    void buildsAThreeLineEnvelopeWithoutPii() {
        SentryEnvelopeSender sender = new SentryEnvelopeSender(dsn(), MAPPER, "staging", "0.2.0");
        try {
            IllegalStateException error = new IllegalStateException(
                    "failed for user@example.com with password=hunter2 bearer abc.def");
            String envelope = sender.buildEnvelope(error, context());
            String[] lines = envelope.split("\n");
            assertEquals(3, lines.length, "header, item and event lines");

            JsonNode header = read(lines[0]);
            JsonNode item = read(lines[1]);
            JsonNode event = read(lines[2]);
            assertEquals(header.get("event_id").asText(), event.get("event_id").asText());
            assertEquals("event", item.get("type").asText());
            assertEquals("application/json", item.get("content_type").asText());
            assertEquals("error", event.get("level").asText());
            assertEquals("java", event.get("platform").asText());
            assertEquals("staging", event.get("environment").asText());
            assertEquals("0.2.0", event.get("release").asText());
            assertEquals("/api/v1/workshop/jobs/{id}", event.get("transaction").asText());
            assertEquals("INTERNAL_ERROR", event.at("/tags/code").asText());
            assertEquals("500", event.at("/tags/status").asText());
            assertEquals("11111111-1111-1111-1111-111111111111", event.at("/user/id").asText());
            assertEquals("java.lang.IllegalStateException",
                    event.at("/exception/values/0/type").asText());
            assertEquals("request-1", event.at("/extra/requestId").asText());

            for (String leaked : new String[]{"user@example.com", "hunter2", "abc.def"}) {
                assertFalse(envelope.contains(leaked), "PII must never reach the payload: " + leaked);
            }
        } finally {
            sender.close();
        }
    }

    @Test
    void postsTheEnvelopeToTheCompatibleBackend() throws Exception {
        SentryEnvelopeSender sender = new SentryEnvelopeSender(dsn(), MAPPER, null, null,
                Clock.systemUTC());
        try {
            sender.send(new IllegalStateException("boom"), context());
            assertTrue(received.await(5, TimeUnit.SECONDS), "the async sender must deliver");
            assertEquals("/prefix/api/42/envelope/", receivedPath.get());
            assertTrue(receivedAuth.get().contains("sentry_key=public_key"),
                    "auth header carries the DSN key: " + receivedAuth.get());
            assertTrue(receivedAuth.get().contains("sentry_version=7"));
            assertEquals(3, receivedBody.get().split("\n").length);
        } finally {
            sender.close();
        }
    }

    private JsonNode read(String line) {
        try {
            return MAPPER.readTree(line);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }
}
