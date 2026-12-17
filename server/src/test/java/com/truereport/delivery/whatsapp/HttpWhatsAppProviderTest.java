package com.truereport.delivery.whatsapp;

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
 * M5-06: the Cloud API style WhatsApp adapter against a real in-process HTTP
 * server (loopback only - no vendor, no external network). Pins the wire
 * contract (URL, bearer token, template-message JSON, never free text),
 * transient retry with a bounded budget, the non-retryable mapping and the
 * unconfigured failure.
 */
class HttpWhatsAppProviderTest {

    private HttpServer server;
    private final List<Recorded> requests = new CopyOnWriteArrayList<>();
    private final AtomicInteger status = new AtomicInteger(200);
    private final AtomicInteger failuresRemaining = new AtomicInteger();
    private volatile String responseBody =
            "{\"messaging_product\":\"whatsapp\",\"messages\":[{\"id\":\"wamid.HBgM42\"}]}";
    private final ObjectMapper objectMapper = new ObjectMapper();

    private record Recorded(String method, String path, String authorization, String contentType,
                            String body) {
    }

    @BeforeEach
    void startServer() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/123/messages", exchange -> {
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

    private HttpWhatsAppProvider provider(String url, String token, String phoneNumberId,
                                          int maxAttempts) {
        return new HttpWhatsAppProvider(url, token, phoneNumberId, "en", "", 2000, 2000,
                maxAttempts, 0, objectMapper);
    }

    private HttpWhatsAppProvider provider(int maxAttempts) {
        return provider(url(), "token-abc", "123", maxAttempts);
    }

    @Test
    void postsTheTemplateContractAndReportsTheCloudApiMessageId() throws IOException {
        WhatsAppProvider.WhatsAppResult result = provider(3)
                .send("+971500000001", "report_ready", List.of("TrueReport: ready"));

        assertTrue(result.accepted());
        assertEquals("wamid.HBgM42", result.providerMessageId());
        assertEquals(1, requests.size());
        Recorded request = requests.get(0);
        assertEquals("POST", request.method());
        assertEquals("/123/messages", request.path());
        assertEquals("Bearer token-abc", request.authorization());
        assertTrue(request.contentType().startsWith("application/json"));
        JsonNode body = objectMapper.readTree(request.body());
        assertEquals("whatsapp", body.get("messaging_product").asText());
        assertEquals("individual", body.get("recipient_type").asText());
        assertEquals("+971500000001", body.get("to").asText());
        assertEquals("template", body.get("type").asText());
        assertEquals("report_ready", body.get("template").get("name").asText());
        assertEquals("en", body.get("template").get("language").get("code").asText());
        JsonNode component = body.get("template").get("components").get(0);
        assertEquals("body", component.get("type").asText());
        JsonNode parameter = component.get("parameters").get(0);
        assertEquals("text", parameter.get("type").asText());
        assertEquals("TrueReport: ready", parameter.get("text").asText());
        assertTrue(body.get("template").get("components").get(0)
                .get("parameters").get(0).has("text"));
    }

    @Test
    void mapsTheLogicalTemplateKeyToTheConfiguredApprovedName() throws IOException {
        HttpWhatsAppProvider provider = new HttpWhatsAppProvider(url(), "token-abc", "123",
                "es", "report_ready=tr_report_ready,other=tr_other", 2000, 2000, 1, 0,
                objectMapper);

        assertTrue(provider.send("+971500000001", "report_ready", List.of("x")).accepted());
        assertTrue(provider.send("+971500000001", "unmapped_key", List.of("x")).accepted());

        JsonNode first = objectMapper.readTree(requests.get(0).body());
        assertEquals("tr_report_ready", first.get("template").get("name").asText());
        assertEquals("es", first.get("template").get("language").get("code").asText());
        JsonNode second = objectMapper.readTree(requests.get(1).body());
        assertEquals("unmapped_key", second.get("template").get("name").asText());
    }

    @Test
    void emptyParametersOmitTheComponentsArray() throws IOException {
        assertTrue(provider(1).send("+971500000001", "report_ready", List.of()).accepted());
        JsonNode body = objectMapper.readTree(requests.get(0).body());
        assertFalse(body.get("template").has("components"));
    }

    @Test
    void retriesTransientFailuresThenSucceeds() {
        failuresRemaining.set(1);
        WhatsAppProvider.WhatsAppResult result =
                provider(3).send("+971500000001", "report_ready", List.of("hi"));

        assertTrue(result.accepted(), result.errorMessage());
        assertEquals(2, requests.size(), "one retry after the 500");
    }

    @Test
    void boundedRetriesEndInAFailureNeverASuccess() {
        status.set(503);
        WhatsAppProvider.WhatsAppResult result =
                provider(3).send("+971500000001", "report_ready", List.of("hi"));

        assertFalse(result.accepted());
        assertEquals("WHATSAPP_UNAVAILABLE", result.errorCode());
        assertEquals(3, requests.size(), "exactly max-attempts requests");
    }

    @Test
    void nonRetryableRejectionStopsImmediately() {
        status.set(400);
        WhatsAppProvider.WhatsAppResult result =
                provider(3).send("+971500000001", "report_ready", List.of("hi"));

        assertFalse(result.accepted());
        assertEquals("WHATSAPP_REJECTED", result.errorCode());
        assertEquals(1, requests.size());
    }

    @Test
    void acceptedWithoutAVendorIdStillHasAMessageId() {
        responseBody = "";
        WhatsAppProvider.WhatsAppResult result =
                provider(1).send("+971500000001", "report_ready", null);

        assertTrue(result.accepted());
        assertNotNull(result.providerMessageId());
        assertTrue(result.providerMessageId().startsWith("wa-"));
        assertEquals(1, requests.size());
    }

    @Test
    void missingUrlTokenOrPhoneNumberIdFailsWithoutAnyRequest() {
        assertEquals("WHATSAPP_NOT_CONFIGURED", provider("", "token", "123", 1)
                .send("+971500000001", "report_ready", null).errorCode());
        assertEquals("WHATSAPP_NOT_CONFIGURED", provider(url(), "", "123", 1)
                .send("+971500000001", "report_ready", null).errorCode());
        assertEquals("WHATSAPP_NOT_CONFIGURED", provider(url(), "token", "", 1)
                .send("+971500000001", "report_ready", null).errorCode());
        assertEquals("WHATSAPP_NOT_CONFIGURED", provider("not a url", "token", "123", 1)
                .send("+971500000001", "report_ready", null).errorCode());
        assertTrue(requests.isEmpty());
    }

    @Test
    void templatesParseIgnoresMalformedEntries() {
        Map<String, String> parsed =
                HttpWhatsAppProvider.parseTemplates(" a=b , broken, =x, y= , c=d ");
        assertEquals(Map.of("a", "b", "c", "d"), parsed);
        assertTrue(HttpWhatsAppProvider.parseTemplates(null).isEmpty());
    }

    @Test
    void retryableStatuses() {
        assertTrue(HttpWhatsAppProvider.retryable(500));
        assertTrue(HttpWhatsAppProvider.retryable(503));
        assertTrue(HttpWhatsAppProvider.retryable(408));
        assertTrue(HttpWhatsAppProvider.retryable(429));
        assertFalse(HttpWhatsAppProvider.retryable(400));
        assertFalse(HttpWhatsAppProvider.retryable(404));
    }
}
