package com.truereport.identity.sso;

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
 * M5-09: one in-flight OIDC authorize attempt (M5-enterprise §E, V184).
 *
 * <p>The raw {@code state} is never stored - only its SHA-256 hash, exactly
 * like refresh tokens - together with the {@code nonce} the ID token must
 * echo, the {@code redirect_uri} the token exchange must reuse and a short
 * expiry. The callback consumes the row atomically, so a state is single-use
 * and replay-proof.
 */
@Entity
@Table(name = "sso_login_states")
public class SsoLoginState extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "state_hash", columnDefinition = "BINARY(32)", nullable = false)
    private byte[] stateHash;

    @Column(name = "organisation_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationId;

    @Column(name = "nonce", nullable = false, length = 64)
    private String nonce;

    @Column(name = "redirect_uri", nullable = false, length = 500)
    private String redirectUri;

    @Column(name = "expires_at", nullable = false)
    private LocalDateTime expiresAt;

    @Column(name = "consumed_at")
    private LocalDateTime consumedAt;

    protected SsoLoginState() {
    }

    public SsoLoginState(byte[] stateHash, UUID organisationId, String nonce, String redirectUri,
                         LocalDateTime expiresAt) {
        this.stateHash = stateHash;
        this.organisationId = organisationId;
        this.nonce = nonce;
        this.redirectUri = redirectUri;
        this.expiresAt = expiresAt;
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

    public byte[] getStateHash() {
        return stateHash;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public String getNonce() {
        return nonce;
    }

    public String getRedirectUri() {
        return redirectUri;
    }

    public LocalDateTime getExpiresAt() {
        return expiresAt;
    }

    public LocalDateTime getConsumedAt() {
        return consumedAt;
    }
}
