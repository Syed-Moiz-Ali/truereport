package com.truereport.webhook;

import com.truereport.shared.persistence.BaseEntity;
import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M5-04: one delivery attempt log for a webhook subscription
 * (M5-enterprise §D V178 row, renumbered V180).
 *
 * <p>{@code eventId} is the outbox event id: it is stable across retries and
 * is the receiver's dedupe key (§G.5), signed with the payload. The row moves
 * PENDING -> SENT (2xx) or keeps retrying with backoff (PENDING +
 * {@code nextRetryAt}), becoming DEAD after the attempt budget; FAILED is
 * terminal for non-retryable responses and disabled subscriptions.
 */
@Entity
@Table(name = "webhook_deliveries")
public class WebhookDelivery extends BaseEntity {

    public static final String STATUS_PENDING = "PENDING";
    public static final String STATUS_SENT = "SENT";
    public static final String STATUS_FAILED = "FAILED";
    public static final String STATUS_DEAD = "DEAD";

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "subscription_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID subscriptionId;

    @Column(name = "event_id", length = 64, nullable = false)
    private String eventId;

    @Column(name = "event_type", length = 80, nullable = false)
    private String eventType;

    @Column(name = "payload_json", columnDefinition = "TEXT", nullable = false)
    private String payloadJson;

    @Column(name = "status", length = 20, nullable = false)
    private String status;

    @Column(name = "attempts", nullable = false)
    private int attempts;

    @Column(name = "last_attempt_at")
    private LocalDateTime lastAttemptAt;

    @Column(name = "response_status")
    private Integer responseStatus;

    @Column(name = "next_retry_at")
    private LocalDateTime nextRetryAt;

    @Column(name = "last_error", length = 500)
    private String lastError;

    protected WebhookDelivery() {
    }

    public WebhookDelivery(UUID subscriptionId, String eventId, String eventType,
                           String payloadJson) {
        this.id = UuidV7.generate();
        this.subscriptionId = subscriptionId;
        this.eventId = eventId;
        this.eventType = eventType;
        this.payloadJson = payloadJson;
        this.status = STATUS_PENDING;
        this.attempts = 0;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    /** PENDING and past its retry time (or never attempted). */
    public boolean isDue(LocalDateTime now) {
        return STATUS_PENDING.equals(status)
                && (nextRetryAt == null || !nextRetryAt.isAfter(now));
    }

    public boolean isPending() {
        return STATUS_PENDING.equals(status);
    }

    public void sent(int responseStatus, LocalDateTime at) {
        this.attempts++;
        this.lastAttemptAt = at;
        this.responseStatus = responseStatus;
        this.status = STATUS_SENT;
        this.nextRetryAt = null;
        this.lastError = null;
    }

    /** Failed attempt that will be retried at {@code retryAt}. */
    public void retryLater(Integer responseStatus, String error, LocalDateTime retryAt,
                           LocalDateTime at) {
        this.attempts++;
        this.lastAttemptAt = at;
        this.responseStatus = responseStatus;
        this.lastError = truncate(error);
        this.nextRetryAt = retryAt;
        this.status = STATUS_PENDING;
    }

    /** Terminal failure: no further attempt (non-retryable or budget exhausted). */
    public void finish(String terminalStatus, Integer responseStatus, String error,
                       LocalDateTime at) {
        this.attempts++;
        this.lastAttemptAt = at;
        this.responseStatus = responseStatus;
        this.lastError = truncate(error);
        this.nextRetryAt = null;
        this.status = terminalStatus;
    }

    private static String truncate(String value) {
        if (value == null) {
            return null;
        }
        return value.length() <= 500 ? value : value.substring(0, 500);
    }

    public UUID getId() {
        return id;
    }

    public UUID getSubscriptionId() {
        return subscriptionId;
    }

    public String getEventId() {
        return eventId;
    }

    public String getEventType() {
        return eventType;
    }

    public String getPayloadJson() {
        return payloadJson;
    }

    public String getStatus() {
        return status;
    }

    public int getAttempts() {
        return attempts;
    }

    public LocalDateTime getLastAttemptAt() {
        return lastAttemptAt;
    }

    public Integer getResponseStatus() {
        return responseStatus;
    }

    public LocalDateTime getNextRetryAt() {
        return nextRetryAt;
    }

    public String getLastError() {
        return lastError;
    }
}
