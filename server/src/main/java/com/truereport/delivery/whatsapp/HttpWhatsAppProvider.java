package com.truereport.delivery.whatsapp;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * M5-06: WhatsApp Cloud API style HTTP adapter (M5-enterprise §E/§M).
 *
 * <p>Contract: {@code POST <WHATSAPP_PROVIDER_URL>/<WHATSAPP_PHONE_NUMBER_ID>/messages}
 * with {@code Authorization: Bearer <WHATSAPP_ACCESS_TOKEN>} and a template
 * message body - WhatsApp rejects free text outside a customer-service window:
 * <pre>
 * {"messaging_product":"whatsapp","recipient_type":"individual","to":"+971...",
 *  "type":"template",
 *  "template":{"name":"&lt;approved name&gt;","language":{"code":"en"},
 *              "components":[{"type":"body","parameters":[{"type":"text","text":"..."}]}]}}
 * </pre>
 * The approved template name is looked up from the logical {@code templateKey}
 * via {@code WHATSAPP_TEMPLATES} ({@code key=name,...}); an unmapped key is its
 * own name. A vendor-specific adapter replaces only this class.
 *
 * <p>Values are env-only; a blank or placeholder value is rejected by
 * {@code ProductionSafetyGuard} in prod (M0-03) and a missing URL/token/phone
 * id fails the send with {@code WHATSAPP_NOT_CONFIGURED} instead of pretending
 * success. Transient failures (5xx/408/429/IO) are retried up to a small
 * bounded budget here; long backoff belongs to the delivery worker's retry,
 * never to a business transaction.
 */
@Component
@ConditionalOnProperty(name = "truereport.whatsapp.provider", havingValue = "http")
public class HttpWhatsAppProvider implements WhatsAppProvider {

    static final String MESSAGES_PATH = "/messages";
    static final String DEFAULT_TEMPLATE_NAME = "report_ready";

    private final String url;
    private final String accessToken;
    private final String phoneNumberId;
    private final String templateLanguage;
    private final Map<String, String> templates;
    private final ObjectMapper objectMapper;
    private final HttpClient http;
    private final Duration requestTimeout;
    private final int maxAttempts;
    private final long retryBackoffMs;

    public HttpWhatsAppProvider(@Value("${truereport.whatsapp.url:}") String url,
                                @Value("${truereport.whatsapp.access-token:}") String accessToken,
                                @Value("${truereport.whatsapp.phone-number-id:}")
                                String phoneNumberId,
                                @Value("${truereport.whatsapp.template-language:en}")
                                String templateLanguage,
                                @Value("${truereport.whatsapp.templates:}") String templates,
                                @Value("${truereport.whatsapp.connect-timeout-ms:5000}")
                                long connectTimeoutMs,
                                @Value("${truereport.whatsapp.request-timeout-ms:10000}")
                                long requestTimeoutMs,
                                @Value("${truereport.whatsapp.max-attempts:2}") int maxAttempts,
                                @Value("${truereport.whatsapp.retry-backoff-ms:250}")
                                long retryBackoffMs,
                                ObjectMapper objectMapper) {
        this.url = url == null ? "" : url.trim();
        this.accessToken = accessToken == null ? "" : accessToken.trim();
        this.phoneNumberId = phoneNumberId == null ? "" : phoneNumberId.trim();
        this.templateLanguage = templateLanguage == null || templateLanguage.isBlank()
                ? "en" : templateLanguage.trim();
        this.templates = parseTemplates(templates);
        this.objectMapper = objectMapper;
        this.requestTimeout = Duration.ofMillis(Math.max(1, requestTimeoutMs));
        this.maxAttempts = Math.max(1, maxAttempts);
        this.retryBackoffMs = Math.max(0, retryBackoffMs);
        this.http = HttpClient.newBuilder()
                .connectTimeout(Duration.ofMillis(Math.max(1, connectTimeoutMs)))
                .build();
    }

    @Override
    public String name() {
        return "http";
    }

    @Override
    public WhatsAppResult send(String to, String templateKey, List<String> params) {
        if (url.isEmpty() || accessToken.isEmpty() || phoneNumberId.isEmpty()) {
            return WhatsAppResult.failed("WHATSAPP_NOT_CONFIGURED",
                    "WhatsApp gateway is not configured");
        }
        URI uri;
        try {
            uri = URI.create(endpoint());
        } catch (RuntimeException exception) {
            return WhatsAppResult.failed("WHATSAPP_NOT_CONFIGURED",
                    "WhatsApp gateway URL is invalid");
        }
        HttpRequest request;
        try {
            request = HttpRequest.newBuilder(uri)
                    .timeout(requestTimeout)
                    .header("Content-Type", "application/json")
                    .header("Authorization", "Bearer " + accessToken)
                    .header("User-Agent", "TrueReport-WhatsApp/1")
                    .POST(HttpRequest.BodyPublishers.ofString(
                            payload(to, templateKey, params), StandardCharsets.UTF_8))
                    .build();
        } catch (RuntimeException exception) {
            return WhatsAppResult.failed("WHATSAPP_NOT_CONFIGURED",
                    "WhatsApp gateway URL is invalid");
        }
        String lastError = "WhatsApp gateway is unavailable";
        for (int attempt = 1; attempt <= maxAttempts; attempt++) {
            try {
                HttpResponse<String> response =
                        http.send(request, HttpResponse.BodyHandlers.ofString());
                int status = response.statusCode();
                if (status >= 200 && status < 300) {
                    return WhatsAppResult.accepted(providerMessageId(response.body()));
                }
                if (!retryable(status)) {
                    return WhatsAppResult.failed("WHATSAPP_REJECTED",
                            "WhatsApp gateway rejected: HTTP " + status);
                }
                lastError = "WhatsApp gateway error: HTTP " + status;
            } catch (InterruptedException exception) {
                Thread.currentThread().interrupt();
                return WhatsAppResult.failed("WHATSAPP_INTERRUPTED",
                        "WhatsApp send was interrupted");
            } catch (IOException | RuntimeException exception) {
                lastError = "WhatsApp gateway is unavailable";
            }
            if (attempt < maxAttempts) {
                backoff(attempt);
            }
        }
        return WhatsAppResult.failed("WHATSAPP_UNAVAILABLE", lastError);
    }

    /** Cloud API message endpoint: base URL + phone number id + {@code /messages}. */
    private String endpoint() {
        String base = url.endsWith("/") ? url.substring(0, url.length() - 1) : url;
        return base + "/" + phoneNumberId + MESSAGES_PATH;
    }

    private String payload(String to, String templateKey, List<String> params) {
        List<String> values = params == null ? List.of() : params;
        Map<String, Object> template = new LinkedHashMap<>();
        template.put("name", templateName(templateKey));
        template.put("language", Map.of("code", templateLanguage));
        if (!values.isEmpty()) {
            List<Map<String, Object>> parameters = new ArrayList<>();
            for (String value : values) {
                parameters.add(Map.of("type", "text", "text", value == null ? "" : value));
            }
            template.put("components", List.of(Map.of("type", "body", "parameters", parameters)));
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("messaging_product", "whatsapp");
        body.put("recipient_type", "individual");
        body.put("to", to);
        body.put("type", "template");
        body.put("template", template);
        try {
            return objectMapper.writeValueAsString(body);
        } catch (IOException exception) {
            throw new IllegalStateException("Cannot serialise the WhatsApp payload", exception);
        }
    }

    /** Logical key to approved template name; an unmapped key is its own name. */
    private String templateName(String templateKey) {
        String key = templateKey == null ? "" : templateKey.trim();
        if (key.isEmpty()) {
            return DEFAULT_TEMPLATE_NAME;
        }
        String mapped = templates.get(key);
        return mapped == null || mapped.isBlank() ? key : mapped;
    }

    static Map<String, String> parseTemplates(String value) {
        Map<String, String> parsed = new LinkedHashMap<>();
        if (value == null) {
            return parsed;
        }
        for (String entry : value.split(",")) {
            String trimmed = entry.trim();
            int separator = trimmed.indexOf('=');
            if (separator <= 0 || separator == trimmed.length() - 1) {
                continue;
            }
            parsed.put(trimmed.substring(0, separator).trim(),
                    trimmed.substring(separator + 1).trim());
        }
        return parsed;
    }

    /** Vendor message id from the Cloud API envelope or the common spellings. */
    private String providerMessageId(String responseBody) {
        if (responseBody != null && !responseBody.isBlank()) {
            try {
                JsonNode root = objectMapper.readTree(responseBody);
                JsonNode messages = root.get("messages");
                if (messages != null && messages.isArray() && !messages.isEmpty()) {
                    JsonNode id = messages.get(0).get("id");
                    if (id != null && !id.isNull()) {
                        return id.asText();
                    }
                }
                for (String field : new String[]{"id", "messageId", "message_id"}) {
                    JsonNode value = root.get(field);
                    if (value != null && !value.isNull()) {
                        return value.asText();
                    }
                }
            } catch (IOException ignored) {
                // A non-JSON 2xx body is still an accepted send.
            }
        }
        return "wa-" + UUID.randomUUID();
    }

    static boolean retryable(int status) {
        return status == 408 || status == 429 || status >= 500;
    }

    private void backoff(int attempt) {
        if (retryBackoffMs == 0) {
            return;
        }
        try {
            Thread.sleep(retryBackoffMs * attempt);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
        }
    }
}
