package com.truereport.webhook;

import com.truereport.shared.persistence.BaseEntity;
import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.util.List;
import java.util.UUID;

/**
 * M5-04: one outbound webhook subscription (M5-enterprise §D V178 row,
 * renumbered V180). Organisation-owned; the endpoint URL is customer-
 * controlled and the signing secret is stored only as SecretCipher
 * ciphertext ({@code secret_enc}). {@code events} is a csv of
 * {@link WebhookEventType} names.
 *
 * <p>DELETE from the API deactivates instead of deleting: deliveries keep the
 * subscription FK, and the history stays inspectable ({@code active} false).
 */
@Entity
@Table(name = "webhook_subscriptions")
public class WebhookSubscription extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "organisation_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationId;

    @Column(name = "url", nullable = false, length = 500)
    private String url;

    /** AES-GCM ciphertext (SecretCipher); the raw secret is shown once. */
    @Column(name = "secret_enc", columnDefinition = "VARBINARY(512)", nullable = false)
    private byte[] secretEnc;

    @Column(name = "events", nullable = false, length = 255)
    private String events;

    @Column(name = "active", nullable = false)
    private boolean active;

    @Column(name = "description", length = 255)
    private String description;

    @Column(name = "created_by", columnDefinition = "BINARY(16)")
    private UUID createdBy;

    protected WebhookSubscription() {
    }

    public WebhookSubscription(UUID organisationId, String url, byte[] secretEnc,
                               String events, String description, UUID createdBy) {
        this.id = UuidV7.generate();
        this.organisationId = organisationId;
        this.url = url;
        this.secretEnc = secretEnc;
        this.events = events;
        this.description = description;
        this.createdBy = createdBy;
        this.active = true;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    public List<String> eventList() {
        if (events == null || events.isBlank()) {
            return List.of();
        }
        return java.util.Arrays.stream(events.split(","))
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .toList();
    }

    /** Active and subscribed to this event type - the fan-out match. */
    public boolean subscribesTo(String eventType) {
        return active && eventType != null && eventList().contains(eventType);
    }

    public void deactivate() {
        this.active = false;
    }

    public UUID getId() {
        return id;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public String getUrl() {
        return url;
    }

    public byte[] getSecretEnc() {
        return secretEnc;
    }

    public String getEvents() {
        return events;
    }

    public boolean isActive() {
        return active;
    }

    public String getDescription() {
        return description;
    }

    public UUID getCreatedBy() {
        return createdBy;
    }
}
