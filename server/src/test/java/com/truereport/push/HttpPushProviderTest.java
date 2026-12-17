package com.truereport.push;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-07: the FCM HTTP v1 style adapter against a real in-process HTTP server
 * (loopback only - no vendor, no external network). Pins the wire contract
 * (endpoint, bearer token, message envelope), transient retry with a bounded
 * budget, the non-retryable mapping, the UNREGISTERED (404/410) invalid-token
 * signal and the unconfigured failure.
 */
class HttpPushProviderTest {

    private static final String SEND_PATH = "/v1/projects/test-project/messages:send";

    private HttpServer server;
    private final List<Recorded> requests = new CopyOnWriteArrayList<>();
    private final AtomicInteger status = new AtomicInteger(200);
    private final AtomicInteger failuresRemaining = new AtomicInteger();
    private volatile String responseBody = "{\"name\":\"projects/test-project/messages/42\"}";
    private final ObjectMapper objectMapper = new ObjectMapper();

    private record Recorded(String method, String path, String authorization, String contentType,
                            String body) {
    }

    @BeforeEach
    void startServer() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext(SEND_PATH, exchange -> {
            byte[] body = exchange.getRequestBody().readAllBytes();
            var headers = exchange.getRequestHeaders();
            requests.add(new Recorded(exchange.getRequestMethod(),
                    exchange.getRequestURI().getPath(),
                    headers.getFirst("Authorization"),
                    headers.getFirst("Content-Type"),
                    new String(body, StandardCharsets.UTF_8)));
            int armedFailure = failuresRemaining.getAndUpdate(value -> Math.max(0, value - 1));
            int code = armedFailure > 0 ? 500 : status.get();
            byte[] out = responseBody.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(code, out.length);
            exchange.getResponseBody().write(out);
            exchange.close();
        });
        server.start();
    }

    @AfterEach
    void stopServer() {
        server.stop(0);
    }

    private String url() {
        return "http://127.0.0.1:" + server.getAddress().getPort();
    }

    private HttpPushProvider provider(String url, String token, String projectId, int maxAttempts) {
        return new HttpPushProvider(url, token, projectId, 2000, 2000, maxAttempts, 0,
                objectMapper);
    }

    private HttpPushProvider provider(int maxAttempts) {
        return provider(url(), "token-abc", "test-project", maxAttempts);
    }

    private static PushProvider.PushMessage message() {
        return new PushProvider.PushMessage("device-token-1", "ANDROID", "TrueReport",
                "New job assignment: JOB-1",
                Map.of("type", "JOB_ASSIGNED", "jobId", "j-1", "reference", "JOB-1"));
    }

    @Test
    void postsTheFcmV1ContractWithTheBearerToken() throws IOException {
        PushProvider.PushResult result = provider(3).send(message());

        assertTrue(result.accepted());
        assertEquals("projects/test-project/messages/42", result.providerMessageId());
        assertEquals(1, requests.size());
        Recorded request = requests.get(0);
        assertEquals("POST", request.method());
        assertEquals(SEND_PATH, request.path());
        assertEquals("Bearer token-abc", request.authorization());
        assertTrue(request.contentType().startsWith("application/json"));
        JsonNode body = objectMapper.readTree(request.body());
        JsonNode message = body.get("message");
        assertEquals("device-token-1", message.get("token").asText());
        assertEquals("TrueReport", message.get("notification").get("title").asText());
        assertEquals("New job assignment: JOB-1",
                message.get("notification").get("body").asText());
        assertEquals("JOB_ASSIGNED", message.get("data").get("type").asText());
        assertEquals("j-1", message.get("data").get("jobId").asText());
        assertEquals("JOB-1", message.get("data").get("reference").asText());
    }

    @Test
    void withoutAProjectIdTheConfiguredUrlIsUsedVerbatim() throws IOException {
        server.createContext("/push", exchange -> {
            byte[] body = exchange.getRequestBody().readAllBytes();
            requests.add(new Recorded(exchange.getRequestMethod(),
                    exchange.getRequestURI().getPath(),
                    exchange.getRequestHeaders().getFirst("Authorization"),
                    exchange.getRequestHeaders().getFirst("Content-Type"),
                    new String(body, StandardCharsets.UTF_8)));
            exchange.sendResponseHeaders(200, -1);
            exchange.close();
        });

        PushProvider.PushResult result =
                provider(url() + "/push/", "token-abc", "", 1).send(message());

        assertTrue(result.accepted());
        assertEquals("/push", requests.get(0).path());
    }

    @Test
    void emptyDataIsOmittedFromTheEnvelope() throws IOException {
        assertTrue(provider(1).send(new PushProvider.PushMessage("device-token-1", "IOS",
                "Title", "Body", Map.of())).accepted());

        JsonNode message = objectMapper.readTree(requests.get(0).body()).get("message");
        assertFalse(message.has("data"));
    }

    @Test
    void retriesTransientFailuresThenSucceeds() {
        failuresRemaining.set(1);
        PushProvider.PushResult result = provider(3).send(message());

        assertTrue(result.accepted(), result.errorMessage());
        assertEquals(2, requests.size(), "one retry after the 500");
    }

    @Test
    void boundedRetriesEndInAFailureNeverASuccess() {
        status.set(503);
        PushProvider.PushResult result = provider(3).send(message());

        assertFalse(result.accepted());
        assertEquals("PUSH_UNAVAILABLE", result.errorCode());
        assertEquals(3, requests.size(), "exactly max-attempts requests");
    }

    @Test
    void nonRetryableRejectionStopsImmediately() {
        status.set(400);
        PushProvider.PushResult result = provider(3).send(message());

        assertFalse(result.accepted());
        assertFalse(result.invalidToken());
        assertEquals("PUSH_REJECTED", result.errorCode());
        assertEquals(1, requests.size());
    }

    @Test
    void unregisteredAnswersAreInvalidTokenNeverRetried() {
        for (int code : new int[]{404, 410}) {
            requests.clear();
            status.set(code);
            PushProvider.PushResult result = provider(3).send(message());

            assertFalse(result.accepted());
            assertTrue(result.invalidToken(), "HTTP " + code + " means UNREGISTERED");
            assertEquals("PUSH_TOKEN_INVALID", result.errorCode());
            assertEquals(1, requests.size(), "an invalid token is not retried");
        }
    }

    @Test
    void acceptedWithoutAVendorNameStillHasAMessageId() {
        responseBody = "";
        PushProvider.PushResult result = provider(1).send(message());

        assertTrue(result.accepted());
        assertNotNull(result.providerMessageId());
        assertTrue(result.providerMessageId().startsWith("push-"));
    }

    @Test
    void missingUrlOrTokenFailsWithoutAnyRequest() {
        assertEquals("PUSH_NOT_CONFIGURED", provider("", "token", "p", 1)
                .send(message()).errorCode());
        assertEquals("PUSH_NOT_CONFIGURED", provider(url(), "", "p", 1)
                .send(message()).errorCode());
        assertEquals("PUSH_NOT_CONFIGURED", provider("not a url", "token", "p", 1)
                .send(message()).errorCode());
        assertTrue(requests.isEmpty());
    }

    @Test
    void emptyTokenIsInvalidBeforeAnyRequest() {
        PushProvider.PushResult result = provider(1).send(
                new PushProvider.PushMessage(" ", "ANDROID", "T", "B", Map.of()));

        assertFalse(result.accepted());
        assertTrue(result.invalidToken());
        assertTrue(requests.isEmpty());
    }

    @Test
    void retryableAndUnregisteredStatuses() {
        assertTrue(HttpPushProvider.retryable(500));
        assertTrue(HttpPushProvider.retryable(503));
        assertTrue(HttpPushProvider.retryable(408));
        assertTrue(HttpPushProvider.retryable(429));
        assertFalse(HttpPushProvider.retryable(400));
        assertFalse(HttpPushProvider.retryable(404));
        assertTrue(HttpPushProvider.unregistered(404));
        assertTrue(HttpPushProvider.unregistered(410));
        assertFalse(HttpPushProvider.unregistered(400));
        assertFalse(HttpPushProvider.unregistered(500));
    }
}
