package com.truereport.webhook;

import com.truereport.shared.security.SecretCipher;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDateTime;

/**
 * M5-04: delivers one queued webhook attempt (M5-enterprise §E/§G).
 *
 * <p>Each attempt runs in its own worker transaction, never a business one:
 * the outbox writer only appends a row inside the business tx, and the
 * dispatcher picks it up later. The request is bounded by connect/request
 * timeouts so a dead receiver cannot pin the worker. At-least-once is the
 * contract: a crash after the receiver processed the request re-delivers,
 * which is why {@code eventId} is stable and signed.
 */
@Service
public class WebhookDeliveryWorker {

    private final WebhookDeliveryRepository deliveries;
    private final WebhookSubscriptionRepository subscriptions;
    private final SecretCipher cipher;
    private final WebhookSigner signer;
    private final MeterRegistry meterRegistry;
    private final Clock clock;
    private final HttpClient http;
    private final Duration requestTimeout;
    private final int maxAttempts;

    public WebhookDeliveryWorker(WebhookDeliveryRepository deliveries,
                                 WebhookSubscriptionRepository subscriptions,
                                 SecretCipher cipher,
                                 WebhookSigner signer,
                                 MeterRegistry meterRegistry,
                                 Clock clock,
                                 @Value("${truereport.webhook.connect-timeout-ms:5000}")
                                 long connectTimeoutMs,
                                 @Value("${truereport.webhook.request-timeout-ms:10000}")
                                 long requestTimeoutMs,
                                 @Value("${truereport.webhook.max-attempts:8}") int maxAttempts) {
        this.deliveries = deliveries;
        this.subscriptions = subscriptions;
        this.cipher = cipher;
        this.signer = signer;
        this.meterRegistry = meterRegistry;
        this.clock = clock;
        this.maxAttempts = maxAttempts;
        this.requestTimeout = Duration.ofMillis(requestTimeoutMs);
        this.http = HttpClient.newBuilder()
                .connectTimeout(Duration.ofMillis(connectTimeoutMs))
                .build();
    }

    /** One attempt for one delivery row; a no-op when it is not due any more. */
    @Transactional
    public void deliver(java.util.UUID deliveryId) {
        WebhookDelivery delivery = deliveries.findById(deliveryId).orElse(null);
        if (delivery == null) {
            return;
        }
        LocalDateTime now = LocalDateTime.now(clock);
        if (!delivery.isDue(now)) {
            return;
        }
        WebhookSubscription subscription =
                subscriptions.findById(delivery.getSubscriptionId()).orElse(null);
        if (subscription == null || !subscription.isActive()) {
            delivery.finish(WebhookDelivery.STATUS_FAILED, null, "SUBSCRIPTION_INACTIVE", now);
            deliveries.save(delivery);
            count(delivery);
            return;
        }
        String timestamp = Instant.now(clock).toString();
        String signature = signer.sign(cipher.decrypt(subscription.getSecretEnc()),
                delivery.getEventId(), timestamp, delivery.getPayloadJson());
        HttpRequest request = HttpRequest.newBuilder(URI.create(subscription.getUrl()))
                .timeout(requestTimeout)
                .header("Content-Type", "application/json")
                .header("User-Agent", "TrueReport-Webhooks/1")
                .header(WebhookSigner.EVENT_ID_HEADER, delivery.getEventId())
                .header(WebhookSigner.EVENT_TYPE_HEADER, delivery.getEventType())
                .header(WebhookSigner.TIMESTAMP_HEADER, timestamp)
                .header(WebhookSigner.SIGNATURE_HEADER, signature)
                .header(WebhookSigner.DELIVERY_ID_HEADER, delivery.getId().toString())
                .POST(HttpRequest.BodyPublishers.ofString(
                        delivery.getPayloadJson(), StandardCharsets.UTF_8))
                .build();
        try {
            HttpResponse<Void> response =
                    http.send(request, HttpResponse.BodyHandlers.discarding());
            int status = response.statusCode();
            if (status >= 200 && status < 300) {
                delivery.sent(status, now);
            } else {
                recordFailure(delivery, status, "HTTP " + status, now);
            }
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            recordFailure(delivery, null, "INTERRUPTED", now);
        } catch (Exception exception) {
            recordFailure(delivery, null,
                    exception.getClass().getSimpleName()
                            + (exception.getMessage() == null ? "" : ": " + exception.getMessage()),
                    now);
        }
        deliveries.save(delivery);
        count(delivery);
    }

    private void recordFailure(WebhookDelivery delivery, Integer status, String error,
                               LocalDateTime now) {
        int attempt = delivery.getAttempts() + 1;
        if (status == null || WebhookRetryPolicy.retryable(status)) {
            if (attempt >= maxAttempts) {
                delivery.finish(WebhookDelivery.STATUS_DEAD, status, error, now);
            } else {
                delivery.retryLater(status, error,
                        now.plus(WebhookRetryPolicy.delayAfter(attempt)), now);
            }
        } else {
            delivery.finish(WebhookDelivery.STATUS_FAILED, status, error, now);
        }
    }

    private void count(WebhookDelivery delivery) {
        meterRegistry.counter("truereport.webhook.deliveries",
                "status", delivery.getStatus()).increment();
    }
}
