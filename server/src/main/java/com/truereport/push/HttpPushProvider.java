package com.truereport.push;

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
 * M5-07: FCM HTTP v1 style push adapter (M5-enterprise §C.4/§E/§M).
 *
 * <p>The FCM project and the Apple key are the founder's external items, so the
 * wire contract is the documented FCM HTTP v1 one:
 * {@code POST <PUSH_PROVIDER_URL>/v1/projects/<PUSH_PROJECT_ID>/messages:send}
 * (the project segment is omitted when {@code PUSH_PROJECT_ID} is blank, so a
 * test receiver or a vendor-compatible gateway can take the full URL as-is)
 * with {@code Authorization: Bearer <PUSH_ACCESS_TOKEN>} and
 * <pre>
 * {"message":{"token":"&lt;device token&gt;",
 *             "notification":{"title":"...","body":"..."},
 *             "data":{"type":"JOB_ASSIGNED","jobId":"...","reference":"..."}}}
 * </pre>
 * The service-account JSON is exchanged for the short-lived access token by
 * the deployment (Google auth libraries) and supplied as
 * {@code PUSH_ACCESS_TOKEN}; this class never handles the JSON key. A
 * vendor-specific adapter replaces only this class (APNs, for iOS, is such a
 * follow-up behind the same {@link PushProvider} seam).
 *
 * <p>Values are env-only; a blank or placeholder value is rejected by
 * {@code ProductionSafetyGuard} in prod (M0-03) and a missing URL/token fails
 * the send with {@code PUSH_NOT_CONFIGURED} instead of pretending success.
 * Transient failures (5xx/408/429/IO) are retried up to a small bounded budget
 * here; long backoff belongs to a worker, never to a business transaction.
 * An UNREGISTERED answer (FCM 404/410) is reported as an invalid token so the
 * caller deactivates the row.
 */
@Component
@ConditionalOnProperty(name = "truereport.push.provider", havingValue = "http")
public class HttpPushProvider implements PushProvider {

    static final String MESSAGES_SEND_PATH = "/messages:send";

    private final String url;
    private final String accessToken;
    private final String projectId;
    private final ObjectMapper objectMapper;
    private final HttpClient http;
    private final Duration requestTimeout;
    private final int maxAttempts;
    private final long retryBackoffMs;

    public HttpPushProvider(@Value("${truereport.push.url:}") String url,
                            @Value("${truereport.push.access-token:}") String accessToken,
                            @Value("${truereport.push.project-id:}") String projectId,
                            @Value("${truereport.push.connect-timeout-ms:5000}")
                            long connectTimeoutMs,
                            @Value("${truereport.push.request-timeout-ms:10000}")
                            long requestTimeoutMs,
                            @Value("${truereport.push.max-attempts:2}") int maxAttempts,
                            @Value("${truereport.push.retry-backoff-ms:250}")
                            long retryBackoffMs,
                            ObjectMapper objectMapper) {
        this.url = url == null ? "" : url.trim();
        this.accessToken = accessToken == null ? "" : accessToken.trim();
        this.projectId = projectId == null ? "" : projectId.trim();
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
    public PushResult send(PushMessage message) {
        if (url.isEmpty() || accessToken.isEmpty()) {
            return PushResult.failed("PUSH_NOT_CONFIGURED", "Push gateway is not configured");
        }
        if (message == null || message.token() == null || message.token().isBlank()) {
            return PushResult.invalidToken("PUSH_TOKEN_INVALID", "The device token is empty");
        }
        URI uri;
        try {
            uri = URI.create(endpoint());
        } catch (RuntimeException exception) {
            return PushResult.failed("PUSH_NOT_CONFIGURED", "Push gateway URL is invalid");
        }
        HttpRequest request;
        try {
            request = HttpRequest.newBuilder(uri)
                    .timeout(requestTimeout)
                    .header("Content-Type", "application/json")
                    .header("Authorization", "Bearer " + accessToken)
                    .header("User-Agent", "TrueReport-Push/1")
                    .POST(HttpRequest.BodyPublishers.ofString(payload(message),
                            StandardCharsets.UTF_8))
                    .build();
        } catch (RuntimeException exception) {
            return PushResult.failed("PUSH_NOT_CONFIGURED", "Push gateway URL is invalid");
        }
        String lastError = "Push gateway is unavailable";
        for (int attempt = 1; attempt <= maxAttempts; attempt++) {
            try {
                HttpResponse<String> response =
                        http.send(request, HttpResponse.BodyHandlers.ofString());
                int status = response.statusCode();
                if (status >= 200 && status < 300) {
                    return PushResult.accepted(providerMessageId(response.body()));
                }
                if (unregistered(status)) {
                    return PushResult.invalidToken("PUSH_TOKEN_INVALID",
                            "The provider no longer knows this device token");
                }
                if (!retryable(status)) {
                    return PushResult.failed("PUSH_REJECTED",
                            "Push gateway rejected: HTTP " + status);
                }
                lastError = "Push gateway error: HTTP " + status;
            } catch (InterruptedException exception) {
                Thread.currentThread().interrupt();
                return PushResult.failed("PUSH_INTERRUPTED", "Push send was interrupted");
            } catch (IOException | RuntimeException exception) {
                lastError = "Push gateway is unavailable";
            }
            if (attempt < maxAttempts) {
                backoff(attempt);
            }
        }
        return PushResult.failed("PUSH_UNAVAILABLE", lastError);
    }

    /**
     * FCM HTTP v1 answers 404 for UNREGISTERED tokens; the legacy API used 410.
     * Both mean "this token is dead", never a transient error.
     */
    static boolean unregistered(int status) {
        return status == 404 || status == 410;
    }

    static boolean retryable(int status) {
        return status == 408 || status == 429 || status >= 500;
    }

    /** Base URL + project path, or the configured URL verbatim without a project id. */
    private String endpoint() {
        String base = url.endsWith("/") ? url.substring(0, url.length() - 1) : url;
        if (projectId.isEmpty()) {
            return base;
        }
        return base + "/v1/projects/" + projectId + MESSAGES_SEND_PATH;
    }

    private String payload(PushMessage message) {
        Map<String, Object> notification = new LinkedHashMap<>();
        notification.put("title", message.title() == null ? "" : message.title());
        notification.put("body", message.body() == null ? "" : message.body());
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("token", message.token());
        body.put("notification", notification);
        if (message.data() != null && !message.data().isEmpty()) {
            body.put("data", message.data());
        }
        try {
            return objectMapper.writeValueAsString(Map.of("message", body));
        } catch (IOException exception) {
            throw new IllegalStateException("Cannot serialise the push payload", exception);
        }
    }

    /** FCM returns {"name":"projects/.../messages/<id>"}; accept the common spellings. */
    private String providerMessageId(String responseBody) {
        if (responseBody != null && !responseBody.isBlank()) {
            try {
                JsonNode root = objectMapper.readTree(responseBody);
                for (String field : new String[]{"name", "id", "messageId", "message_id"}) {
                    JsonNode value = root.get(field);
                    if (value != null && !value.isNull()) {
                        return value.asText();
                    }
                }
            } catch (IOException ignored) {
                // A non-JSON 2xx body is still an accepted send.
            }
        }
        return "push-" + UUID.randomUUID();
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
