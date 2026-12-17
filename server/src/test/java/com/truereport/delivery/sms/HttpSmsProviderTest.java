package com.truereport.delivery.sms;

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
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-05: the generic HTTP SMS adapter against a real in-process HTTP server
 * (loopback only - no vendor, no external network). Pins the wire contract
 * (URL, bearer key, sender header, JSON body), transient retry with a bounded
 * budget, the non-retryable mapping and the unconfigured failure.
 */
class HttpSmsProviderTest {

    private HttpServer server;
    private final List<Recorded> requests = new CopyOnWriteArrayList<>();
    private final AtomicInteger status = new AtomicInteger(200);
    private final AtomicInteger failuresRemaining = new AtomicInteger();
    private volatile String responseBody = "{\"id\":\"vendor-42\"}";
    private final ObjectMapper objectMapper = new ObjectMapper();

    private record Recorded(String method, String path, String authorization, String sender,
                            String contentType, String body) {
    }

    @BeforeEach
    void startServer() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/sms/send", exchange -> {
            byte[] body = exchange.getRequestBody().readAllBytes();
            var headers = exchange.getRequestHeaders();
            requests.add(new Recorded(exchange.getRequestMethod(),
                    exchange.getRequestURI().getPath(),
                    headers.getFirst("Authorization"),
                    headers.getFirst(HttpSmsProvider.SENDER_HEADER),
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
        return "http://127.0.0.1:" + server.getAddress().getPort() + "/sms/send";
    }

    private HttpSmsProvider provider(String url, String key, int maxAttempts) {
        return new HttpSmsProvider(url, key, "TRUERPT", 2000, 2000, maxAttempts, 0, objectMapper);
    }

    @Test
    void postsTheDocumentedContractAndReportsTheVendorId() throws IOException {
        SmsProvider.SmsResult result =
                provider(url(), "key-123", 3).send("+971500000001", "TrueReport: ready", "sms.body");

        assertTrue(result.accepted());
        assertEquals("vendor-42", result.providerMessageId());
        assertEquals(1, requests.size());
        Recorded request = requests.get(0);
        assertEquals("POST", request.method());
        assertEquals("/sms/send", request.path());
        assertEquals("Bearer key-123", request.authorization());
        assertEquals("TRUERPT", request.sender());
        assertTrue(request.contentType().startsWith("application/json"));
        JsonNode body = objectMapper.readTree(request.body());
        assertEquals("+971500000001", body.get("to").asText());
        assertEquals("TrueReport: ready", body.get("message").asText());
        assertEquals("TRUERPT", body.get("senderId").asText());
        assertEquals("sms.body", body.get("templateKey").asText());
    }

    @Test
    void retriesTransientFailuresThenSucceeds() {
        failuresRemaining.set(1);
        SmsProvider.SmsResult result = provider(url(), "key-123", 3)
                .send("+971500000001", "hi", "sms.body");

        assertTrue(result.accepted(), result.errorMessage());
        assertEquals(2, requests.size(), "one retry after the 500");
    }

    @Test
    void boundedRetriesEndInAFailureNeverASuccess() {
        status.set(503);
        SmsProvider.SmsResult result = provider(url(), "key-123", 3)
                .send("+971500000001", "hi", "sms.body");

        assertFalse(result.accepted());
        assertEquals("SMS_UNAVAILABLE", result.errorCode());
        assertEquals(3, requests.size(), "exactly max-attempts requests");
    }

    @Test
    void nonRetryableRejectionStopsImmediately() {
        status.set(400);
        SmsProvider.SmsResult result = provider(url(), "key-123", 3)
                .send("+971500000001", "hi", "sms.body");

        assertFalse(result.accepted());
        assertEquals("SMS_REJECTED", result.errorCode());
        assertEquals(1, requests.size());
    }

    @Test
    void acceptedWithoutAVendorIdStillHasAMessageId() {
        responseBody = "";
        SmsProvider.SmsResult result = provider(url(), "key-123", 1)
                .send("+971500000001", "hi", null);

        assertTrue(result.accepted());
        assertNotNull(result.providerMessageId());
        assertTrue(result.providerMessageId().startsWith("sms-"));
        assertEquals(1, requests.size());
    }

    @Test
    void missingUrlOrKeyFailsWithoutAnyRequest() {
        assertFalse(provider("", "key-123", 1).send("+971500000001", "hi", null).accepted());
        assertEquals("SMS_NOT_CONFIGURED",
                provider("", "key-123", 1).send("+971500000001", "hi", null).errorCode());
        assertEquals("SMS_NOT_CONFIGURED",
                provider(url(), "", 1).send("+971500000001", "hi", null).errorCode());
        assertEquals("SMS_NOT_CONFIGURED",
                provider("not a url", "key", 1).send("+971500000001", "hi", null).errorCode());
        assertTrue(requests.isEmpty());
    }

    @Test
    void retryableStatuses() {
        assertTrue(HttpSmsProvider.retryable(500));
        assertTrue(HttpSmsProvider.retryable(503));
        assertTrue(HttpSmsProvider.retryable(408));
        assertTrue(HttpSmsProvider.retryable(429));
        assertFalse(HttpSmsProvider.retryable(400));
        assertFalse(HttpSmsProvider.retryable(404));
    }
}
