package com.truereport.shared.outbox;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * M5-04: one transactional-outbox row (the generic
 * {@code platform_outbox_events} table from V100, whose schema was read before
 * writing - Q33 closure). Writers append rows inside the business transaction
 * they describe, so the event and the state change commit or roll back
 * together; the webhook fan-out worker later turns each row into per
 * subscription deliveries.
 *
 * <p>This entity deliberately does not extend {@code BaseEntity}: the V100
 * table has only {@code created_at} (no {@code updated_at}/{@code version}).
 * {@code id} is a UUID string because the table is VARCHAR(36).
 */
@Entity
@Table(name = "platform_outbox_events")
public class OutboxEvent {

    public static final String STATUS_PENDING = "PENDING";
    public static final String STATUS_PROCESSING = "PROCESSING";
    public static final String STATUS_DONE = "DONE";
    public static final String STATUS_FAILED = "FAILED";
    public static final String STATUS_DEAD_LETTER = "DEAD_LETTER";

    @Id
    @Column(name = "id", length = 36, nullable = false)
    private String id;

    @Column(name = "aggregate_type", length = 60, nullable = false)
    private String aggregateType;

    @Column(name = "aggregate_id", length = 36, nullable = false)
    private String aggregateId;

    @Column(name = "event_type", length = 80, nullable = false)
    private String eventType;

    @Column(name = "payload_json", columnDefinition = "TEXT", nullable = false)
    private String payloadJson;

    @Column(name = "status", length = 20, nullable = false)
    private String status;

    @Column(name = "attempts", nullable = false)
    private int attempts;

    @Column(name = "available_at", nullable = false)
    private LocalDateTime availableAt;

    @Column(name = "locked_by", length = 80)
    private String lockedBy;

    @Column(name = "locked_at")
    private LocalDateTime lockedAt;

    @Column(name = "last_error", columnDefinition = "TEXT")
    private String lastError;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt;

    protected OutboxEvent() {
    }

    public OutboxEvent(String id, String aggregateType, String aggregateId, String eventType,
                       String payloadJson, LocalDateTime createdAt) {
        this.id = id;
        this.aggregateType = aggregateType;
        this.aggregateId = aggregateId;
        this.eventType = eventType;
        this.payloadJson = payloadJson;
        this.status = STATUS_PENDING;
        this.attempts = 0;
        this.availableAt = createdAt;
        this.createdAt = createdAt;
    }

    /** Fan-out finished (delivered to zero or more subscriptions). */
    public void done() {
        this.status = STATUS_DONE;
        this.lockedAt = null;
        this.lockedBy = null;
    }

    /** Fan-out failed; the row is kept with the reason for inspection. */
    public void failed(String reason) {
        this.attempts++;
        this.status = STATUS_FAILED;
        this.lastError = truncate(reason);
        this.lockedAt = null;
        this.lockedBy = null;
    }

    private static String truncate(String value) {
        if (value == null) {
            return null;
        }
        return value.length() <= 1000 ? value : value.substring(0, 1000);
    }

    public String getId() {
        return id;
    }

    public String getAggregateType() {
        return aggregateType;
    }

    public String getAggregateId() {
        return aggregateId;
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

    public LocalDateTime getAvailableAt() {
        return availableAt;
    }

    public String getLockedBy() {
        return lockedBy;
    }

    public LocalDateTime getLockedAt() {
        return lockedAt;
    }

    public String getLastError() {
        return lastError;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }
}
