package com.truereport.identity;

import com.truereport.shared.persistence.BaseEntity;
import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

/**
 * M5-02: organisation API key (M5-enterprise §D, V179).
 *
 * <p>Only a SHA-256 hash of the raw key is stored ({@code keyHash}, BINARY(32),
 * the refresh-token pattern); {@code keyPrefix} is the first 12 characters of
 * the raw key for display. The raw secret exists in memory once, in the
 * creation response, and is never persisted, logged or audited.
 *
 * <p>{@code workshopId} null means an org-wide key (Q89 default: read-only);
 * a key with write scopes must be branch-bound. {@code revokedAt} is checked
 * on every request so revocation is immediate (§G.3).
 */
@Entity
@Table(name = "api_keys")
public class ApiKey extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "organisation_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationId;

    /** NULL = org-wide key; set = key bound to one branch. */
    @Column(name = "workshop_id", columnDefinition = "BINARY(16)")
    private UUID workshopId;

    @Column(name = "name", nullable = false, length = 120)
    private String name;

    /** First 12 characters of the raw key; the only displayable part. */
    @Column(name = "key_prefix", nullable = false, length = 12)
    private String keyPrefix;

    /** SHA-256 of the raw key. Never a raw key, never reversible. */
    @Column(name = "key_hash", columnDefinition = "BINARY(32)", nullable = false)
    private byte[] keyHash;

    /** Comma-separated scope list (see {@link ApiKeyService#SCOPES}). */
    @Column(name = "scopes", nullable = false, length = 255)
    private String scopes;

    @Column(name = "expires_at")
    private LocalDateTime expiresAt;

    @Column(name = "revoked_at")
    private LocalDateTime revokedAt;

    @Column(name = "last_used_at")
    private LocalDateTime lastUsedAt;

    @Column(name = "last_used_ip_hash", columnDefinition = "BINARY(32)")
    private byte[] lastUsedIpHash;

    @Column(name = "created_by", columnDefinition = "BINARY(16)")
    private UUID createdBy;

    protected ApiKey() {
    }

    public ApiKey(UUID organisationId, UUID workshopId, String name, String keyPrefix,
                  byte[] keyHash, String scopes, LocalDateTime expiresAt, UUID createdBy) {
        this.id = UuidV7.generate();
        this.organisationId = organisationId;
        this.workshopId = workshopId;
        this.name = name;
        this.keyPrefix = keyPrefix;
        this.keyHash = keyHash;
        this.scopes = scopes;
        this.expiresAt = expiresAt;
        this.createdBy = createdBy;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    /** Active = not revoked and not expired (expiry NULL means forever). */
    public boolean isActive(LocalDateTime now) {
        return revokedAt == null && (expiresAt == null || expiresAt.isAfter(now));
    }

    public void revoke(LocalDateTime at) {
        this.revokedAt = at;
    }

    public void markUsed(LocalDateTime at, byte[] ipHash) {
        this.lastUsedAt = at;
        this.lastUsedIpHash = ipHash;
    }

    public List<String> scopeList() {
        return ApiKeyService.parseScopes(scopes);
    }

    public UUID getId() {
        return id;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public UUID getWorkshopId() {
        return workshopId;
    }

    public String getName() {
        return name;
    }

    public String getKeyPrefix() {
        return keyPrefix;
    }

    public byte[] getKeyHash() {
        return keyHash;
    }

    public String getScopes() {
        return scopes;
    }

    public LocalDateTime getExpiresAt() {
        return expiresAt;
    }

    public LocalDateTime getRevokedAt() {
        return revokedAt;
    }

    public LocalDateTime getLastUsedAt() {
        return lastUsedAt;
    }

    public byte[] getLastUsedIpHash() {
        return lastUsedIpHash;
    }

    public UUID getCreatedBy() {
        return createdBy;
    }
}
