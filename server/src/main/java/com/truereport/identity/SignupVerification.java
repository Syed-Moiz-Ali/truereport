package com.truereport.identity;

import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M7-01: single-use self-signup email verification (M7-go-to-market §D).
 * Pre-account by design - keyed by the normalised email, no user FK, because
 * no user or tenant row may exist before verification (§G.1). Mirrors
 * {@link PasswordResetToken}: only the SHA-256 hash of the token is stored
 * (BINARY(32)); the raw token exists solely in the emailed link.
 *
 * <p>{@code verify} rotates the stored hash to a short-lived completion
 * credential; {@code complete} stamps {@code consumedAt} (single use).
 */
@Entity
@Table(name = "signup_email_verifications")
public class SignupVerification {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "email_normalized", nullable = false, length = 320)
    private String emailNormalized;

    @Column(name = "token_hash", columnDefinition = "BINARY(32)", nullable = false)
    private byte[] tokenHash;

    @Column(name = "expires_at", nullable = false)
    private LocalDateTime expiresAt;

    @Column(name = "consumed_at")
    private LocalDateTime consumedAt;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt;

    protected SignupVerification() {
    }

    public SignupVerification(String emailNormalized, byte[] tokenHash,
                              LocalDateTime createdAt, LocalDateTime expiresAt) {
        this.emailNormalized = emailNormalized;
        this.tokenHash = tokenHash;
        this.createdAt = createdAt;
        this.expiresAt = expiresAt;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    /** Marks the row used; a later verify/complete with the same token fails. */
    public void consume(LocalDateTime at) {
        this.consumedAt = at;
    }

    /**
     * Replaces the emailed 24h token with the short-lived completion
     * credential: the emailed link stops working the moment it is verified.
     */
    public void rotate(byte[] newTokenHash, LocalDateTime newExpiresAt) {
        this.tokenHash = newTokenHash;
        this.expiresAt = newExpiresAt;
    }

    public UUID getId() {
        return id;
    }

    public String getEmailNormalized() {
        return emailNormalized;
    }

    public byte[] getTokenHash() {
        return tokenHash;
    }

    public LocalDateTime getExpiresAt() {
        return expiresAt;
    }

    public LocalDateTime getConsumedAt() {
        return consumedAt;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }
}
