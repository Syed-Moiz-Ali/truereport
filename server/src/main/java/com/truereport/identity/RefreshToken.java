package com.truereport.identity;

import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "refresh_tokens")
public class RefreshToken {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "user_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID userId;

    @Column(name = "family_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID familyId;

    @Column(name = "token_hash", columnDefinition = "BINARY(32)", nullable = false)
    private byte[] tokenHash;

    @Column(name = "issued_at", nullable = false)
    private LocalDateTime issuedAt;

    @Column(name = "expires_at", nullable = false)
    private LocalDateTime expiresAt;

    @Column(name = "revoked_at")
    private LocalDateTime revokedAt;

    @Column(name = "replaced_by", columnDefinition = "BINARY(16)")
    private UUID replacedBy;

    @Column(name = "ip_hash", columnDefinition = "BINARY(32)")
    private byte[] ipHash;

    @Column(name = "user_agent_hash", columnDefinition = "BINARY(32)")
    private byte[] userAgentHash;

    // M1-03: stored selection (columns added by V161). Null scope on rows
    // issued before M1-03 = legacy session, selection derived at refresh.
    @Column(name = "organisation_id", columnDefinition = "BINARY(16)")
    private UUID organisationId;

    @Column(name = "workshop_id", columnDefinition = "BINARY(16)")
    private UUID workshopId;

    @Column(name = "scope", length = 16)
    private String scope;

    protected RefreshToken() {
    }

    public RefreshToken(UUID userId, UUID familyId, byte[] tokenHash,
                        LocalDateTime issuedAt, LocalDateTime expiresAt) {
        this(userId, familyId, tokenHash, issuedAt, expiresAt, null, null, null);
    }

    public RefreshToken(UUID userId, UUID familyId, byte[] tokenHash,
                        LocalDateTime issuedAt, LocalDateTime expiresAt,
                        UUID organisationId, UUID workshopId, String scope) {
        this.userId = userId;
        this.familyId = familyId;
        this.tokenHash = tokenHash;
        this.issuedAt = issuedAt;
        this.expiresAt = expiresAt;
        this.organisationId = organisationId;
        this.workshopId = workshopId;
        this.scope = scope;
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

    public UUID getUserId() {
        return userId;
    }

    public UUID getFamilyId() {
        return familyId;
    }

    public byte[] getTokenHash() {
        return tokenHash;
    }

    public LocalDateTime getIssuedAt() {
        return issuedAt;
    }

    public LocalDateTime getExpiresAt() {
        return expiresAt;
    }

    public LocalDateTime getRevokedAt() {
        return revokedAt;
    }

    public UUID getReplacedBy() {
        return replacedBy;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public UUID getWorkshopId() {
        return workshopId;
    }

    public String getScope() {
        return scope;
    }

    public void setSelection(UUID organisationId, UUID workshopId, String scope) {
        this.organisationId = organisationId;
        this.workshopId = workshopId;
        this.scope = scope;
    }

    public void revoke(LocalDateTime at, UUID replacement) {
        this.revokedAt = at;
        this.replacedBy = replacement;
    }

    public boolean isActive(LocalDateTime now) {
        return revokedAt == null && expiresAt.isAfter(now);
    }
}
