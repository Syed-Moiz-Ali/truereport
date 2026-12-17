package com.truereport.push;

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
 * M5-07: push device token (M5-enterprise §D, V182).
 *
 * <p>The token is never stored in clear: {@code tokenEnc} is the SecretCipher
 * ciphertext and {@code tokenHash} its SHA-256, so registration dedupes and a
 * send looks rows up without decrypting every token. The UNIQUE
 * (user_id, platform, token_hash) key means the same device token registered
 * again refreshes the row instead of duplicating it (§G.7).
 *
 * <p>{@code active} is a soft switch: sign-out deactivates, and a provider
 * UNREGISTERED answer (FCM 404/410) deactivates, while the row stays for
 * audit. Tokens are USER-scoped - organisation_id is registration context
 * only, never a filter for delivery.
 */
@Entity
@Table(name = "device_tokens")
public class DeviceToken extends BaseEntity {

    /** Only the technician app registers today; the column keeps room for web clients. */
    public static final String APP_CLIENT_TECHNICIAN = "TECHNICIAN";

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "user_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID userId;

    /** Caller's active organisation at registration; NULL for platform-scoped users. */
    @Column(name = "organisation_id", columnDefinition = "BINARY(16)")
    private UUID organisationId;

    @Column(name = "app_client", nullable = false, length = 40)
    private String appClient;

    /** ANDROID | IOS | WEB (§D CHECK). */
    @Column(name = "platform", nullable = false, length = 16)
    private String platform;

    /** SecretCipher ciphertext of the provider token; never the raw value. */
    @Column(name = "token_enc", columnDefinition = "VARBINARY(1024)", nullable = false)
    private byte[] tokenEnc;

    /** SHA-256 of the raw token - the only lookup/dedupe form. */
    @Column(name = "token_hash", columnDefinition = "BINARY(32)", nullable = false)
    private byte[] tokenHash;

    @Column(name = "active", nullable = false)
    private boolean active = true;

    @Column(name = "last_seen_at")
    private LocalDateTime lastSeenAt;

    protected DeviceToken() {
    }

    public DeviceToken(UUID userId, UUID organisationId, String appClient, String platform,
                       byte[] tokenEnc, byte[] tokenHash, LocalDateTime lastSeenAt) {
        this.id = UuidV7.generate();
        this.userId = userId;
        this.organisationId = organisationId;
        this.appClient = appClient;
        this.platform = platform;
        this.tokenEnc = tokenEnc;
        this.tokenHash = tokenHash;
        this.lastSeenAt = lastSeenAt;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    /** Re-registration: refresh the ciphertext (new IV), context and liveness. */
    public void refresh(UUID organisationId, byte[] tokenEnc, LocalDateTime seenAt) {
        if (organisationId != null) {
            this.organisationId = organisationId;
        }
        this.tokenEnc = tokenEnc;
        this.active = true;
        this.lastSeenAt = seenAt;
    }

    public void deactivate(LocalDateTime at) {
        this.active = false;
        this.lastSeenAt = at;
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public String getAppClient() {
        return appClient;
    }

    public String getPlatform() {
        return platform;
    }

    public byte[] getTokenEnc() {
        return tokenEnc;
    }

    public byte[] getTokenHash() {
        return tokenHash;
    }

    public boolean isActive() {
        return active;
    }

    public LocalDateTime getLastSeenAt() {
        return lastSeenAt;
    }
}
