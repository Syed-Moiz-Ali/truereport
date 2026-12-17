package com.truereport.delivery.sms;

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
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

/**
 * M5-05: generic HTTP SMS gateway adapter (M5-enterprise §E/§M).
 *
 * <p>The vendor is the founder's Q88 choice, so the wire contract is the
 * documented generic one: {@code POST <SMS_PROVIDER_URL>} with a JSON body
 * {@code {"to","message","senderId","templateKey"}}, {@code Authorization:
 * Bearer <SMS_PROVIDER_KEY>} and the sender id in {@code X-Sender-Id}. A
 * vendor-specific adapter replaces only this class.
 *
 * <p>Values are env-only ({@code SMS_PROVIDER_URL/KEY/SENDER_ID}); a blank or
 * placeholder value is rejected by {@code ProductionSafetyGuard} in prod
 * (M0-03) and a missing URL/key fails the send with {@code SMS_NOT_CONFIGURED}
 * instead of pretending success. Transient failures (5xx/408/429/IO) are
 * retried up to a small bounded budget here; long backoff belongs to the
 * delivery worker's retry, never to a business transaction.
 */
@Component
@ConditionalOnProperty(name = "truereport.sms.provider", havingValue = "http")
public class HttpSmsProvider implements SmsProvider {

    public static final String SENDER_HEADER = "X-Sender-Id";

    private final String url;
    private final String apiKey;
    private final String senderId;
    private final ObjectMapper objectMapper;
    private final HttpClient http;
    private final Duration requestTimeout;
    private final int maxAttempts;
    private final long retryBackoffMs;

    public HttpSmsProvider(@Value("${truereport.sms.url:}") String url,
                           @Value("${truereport.sms.api-key:}") String apiKey,
                           @Value("${truereport.sms.sender-id:}") String senderId,
                           @Value("${truereport.sms.connect-timeout-ms:5000}") long connectTimeoutMs,
                           @Value("${truereport.sms.request-timeout-ms:10000}") long requestTimeoutMs,
                           @Value("${truereport.sms.max-attempts:2}") int maxAttempts,
                           @Value("${truereport.sms.retry-backoff-ms:250}") long retryBackoffMs,
                           ObjectMapper objectMapper) {
        this.url = url == null ? "" : url.trim();
        this.apiKey = apiKey == null ? "" : apiKey.trim();
        this.senderId = senderId == null ? "" : senderId.trim();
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
    public SmsResult send(String to, String message, String templateKey) {
        if (url.isEmpty() || apiKey.isEmpty()) {
            return SmsResult.failed("SMS_NOT_CONFIGURED", "SMS gateway is not configured");
        }
        URI uri;
        try {
            uri = URI.create(url);
        } catch (RuntimeException exception) {
            return SmsResult.failed("SMS_NOT_CONFIGURED", "SMS gateway URL is invalid");
        }
        HttpRequest request;
        try {
            request = HttpRequest.newBuilder(uri)
                    .timeout(requestTimeout)
                    .header("Content-Type", "application/json")
                    .header("Authorization", "Bearer " + apiKey)
                    .header(SENDER_HEADER, senderId)
                    .header("User-Agent", "TrueReport-SMS/1")
                    .POST(HttpRequest.BodyPublishers.ofString(payload(to, message, templateKey),
                            StandardCharsets.UTF_8))
                    .build();
        } catch (RuntimeException exception) {
            return SmsResult.failed("SMS_NOT_CONFIGURED", "SMS gateway URL is invalid");
        }
        String lastError = "SMS gateway is unavailable";
        for (int attempt = 1; attempt <= maxAttempts; attempt++) {
            try {
                HttpResponse<String> response =
                        http.send(request, HttpResponse.BodyHandlers.ofString());
                int status = response.statusCode();
                if (status >= 200 && status < 300) {
                    return SmsResult.accepted(providerMessageId(response.body()));
                }
                if (!retryable(status)) {
                    return SmsResult.failed("SMS_REJECTED", "SMS gateway rejected: HTTP " + status);
                }
                lastError = "SMS gateway error: HTTP " + status;
            } catch (InterruptedException exception) {
                Thread.currentThread().interrupt();
                return SmsResult.failed("SMS_INTERRUPTED", "SMS send was interrupted");
            } catch (IOException | RuntimeException exception) {
                lastError = "SMS gateway is unavailable";
            }
            if (attempt < maxAttempts) {
                backoff(attempt);
            }
        }
        return SmsResult.failed("SMS_UNAVAILABLE", lastError);
    }

    private String payload(String to, String message, String templateKey) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("to", to);
        body.put("message", message);
        body.put("senderId", senderId);
        body.put("templateKey", templateKey);
        try {
            return objectMapper.writeValueAsString(body);
        } catch (IOException exception) {
            throw new IllegalStateException("Cannot serialise the SMS payload", exception);
        }
    }

    /** Vendor message id from the common response field spellings; null when absent. */
    private String providerMessageId(String responseBody) {
        if (responseBody == null || responseBody.isBlank()) {
            return "sms-" + UUID.randomUUID();
        }
        try {
            JsonNode root = objectMapper.readTree(responseBody);
            for (String field : new String[]{"id", "messageId", "message_id"}) {
                JsonNode value = root.get(field);
                if (value != null && !value.isNull()) {
                    return value.asText();
                }
            }
        } catch (IOException ignored) {
            // A non-JSON 2xx body is still an accepted send.
        }
        return "sms-" + UUID.randomUUID();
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
