package com.truereport.billing;

import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M3-08: one signed gateway webhook receipt (spec M3-billing §D
 * {@code payment_webhook_events}, V176). The row is the idempotency record:
 * (provider, providerEventId) is unique, so a redelivered event is a no-op.
 * Only the payload hash is stored, never the payload itself (§J).
 */
@Entity
@Table(name = "payment_webhook_events")
public class PaymentWebhookEvent {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "provider", nullable = false, length = 24)
    private String provider;

    @Column(name = "provider_event_id", nullable = false, length = 160)
    private String providerEventId;

    @Column(name = "payload_hash", columnDefinition = "BINARY(32)", nullable = false)
    private byte[] payloadHash;

    @Column(name = "received_at", nullable = false)
    private LocalDateTime receivedAt;

    @Column(name = "processed_at")
    private LocalDateTime processedAt;

    protected PaymentWebhookEvent() {
    }

    public PaymentWebhookEvent(String provider, String providerEventId, byte[] payloadHash,
                               LocalDateTime receivedAt, LocalDateTime processedAt) {
        this.provider = provider;
        this.providerEventId = providerEventId;
        this.payloadHash = payloadHash;
        this.receivedAt = receivedAt;
        this.processedAt = processedAt;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    public UUID getId() {
        return id;
    }

    public String getProvider() {
        return provider;
    }

    public String getProviderEventId() {
        return providerEventId;
    }

    public byte[] getPayloadHash() {
        return payloadHash;
    }

    public LocalDateTime getReceivedAt() {
        return receivedAt;
    }

    public LocalDateTime getProcessedAt() {
        return processedAt;
    }
}
