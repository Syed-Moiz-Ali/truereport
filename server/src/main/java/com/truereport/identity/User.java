package com.truereport.identity;

import com.truereport.shared.persistence.BaseEntity;
import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "users")
public class User extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "email", nullable = false, length = 320)
    private String email;

    @Column(name = "email_normalized", nullable = false, length = 320)
    private String emailNormalized;

    @Column(name = "password_hash", nullable = false, length = 255)
    private String passwordHash;

    @Column(name = "display_name", nullable = false, length = 200)
    private String displayName;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 32)
    private UserStatus status = UserStatus.ACTIVE;

    @Column(name = "platform_admin", nullable = false)
    private boolean platformAdmin;

    // M2-01 sub-role: OWNER | BILLING | SUPPORT_RO, null for non-platform users.
    @Column(name = "platform_role", length = 32)
    private String platformRole;

    @Column(name = "totp_enabled", nullable = false)
    private boolean totpEnabled;

    @Column(name = "totp_secret_enc", columnDefinition = "VARBINARY(512)")
    private byte[] totpSecretEnc;

    @Column(name = "totp_last_step")
    private Long totpLastStep;

    @Column(name = "failed_login_count", nullable = false)
    private int failedLoginCount;

    @Column(name = "locked_until")
    private LocalDateTime lockedUntil;

    @Column(name = "totp_failed_count", nullable = false)
    private int totpFailedCount;

    protected User() {
    }

    public User(String email, String passwordHash, String displayName) {
        this.email = email;
        this.emailNormalized = normalizeEmail(email);
        this.passwordHash = passwordHash;
        this.displayName = displayName;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    public static String normalizeEmail(String email) {
        return email == null ? null : email.trim().toLowerCase();
    }

    public UUID getId() {
        return id;
    }

    public String getEmail() {
        return email;
    }

    public String getEmailNormalized() {
        return emailNormalized;
    }

    public String getPasswordHash() {
        return passwordHash;
    }

    public String getDisplayName() {
        return displayName;
    }

    public UserStatus getStatus() {
        return status;
    }

    public boolean isPlatformAdmin() {
        return platformAdmin;
    }

    public String getPlatformRole() {
        return platformRole;
    }

    /**
     * M2-01 defensive legacy rule: a NULL sub-role with the boolean set is a
     * pre-sub-role platform admin and resolves to OWNER everywhere (login
     * claim emission, CurrentUserService acceptance, last-owner guard).
     * The V165 backfill sets OWNER explicitly; this covers rows written by
     * older code paths that only set the boolean.
     */
    public String effectivePlatformRole() {
        if (platformRole != null) {
            return platformRole;
        }
        return platformAdmin ? "OWNER" : null;
    }

    public boolean isTotpEnabled() {
        return totpEnabled;
    }

    public byte[] getTotpSecretEnc() {
        return totpSecretEnc;
    }

    public Long getTotpLastStep() {
        return totpLastStep;
    }

    public void setPasswordHash(String passwordHash) {
        this.passwordHash = passwordHash;
    }

    public void setStatus(UserStatus status) {
        this.status = status;
    }

    /**
     * Sets the sub-role and syncs the transition boolean (role != null).
     * M2-02: the former public {@code setPlatformAdmin(boolean)} setter was
     * removed — it could desync the boolean from the sub-role (e.g. revoke
     * the boolean while a stale OWNER sub-role remained, or set the boolean
     * with no sub-role outside the defensive legacy read path in
     * {@link #effectivePlatformRole()}). No production caller used it.
     */
    public void setPlatformRole(String platformRole) {
        this.platformRole = platformRole;
        this.platformAdmin = platformRole != null;
    }

    public void setTotpSecretEnc(byte[] totpSecretEnc) {
        this.totpSecretEnc = totpSecretEnc;
    }

    public void setTotpEnabled(boolean totpEnabled) {
        this.totpEnabled = totpEnabled;
    }

    public void setTotpLastStep(Long totpLastStep) {
        this.totpLastStep = totpLastStep;
    }

    public boolean isLocked(LocalDateTime now) {
        return lockedUntil != null && lockedUntil.isAfter(now);
    }

    public void recordLoginFailure(LocalDateTime now) {
        failedLoginCount++;
        if (failedLoginCount >= 5) {
            lockedUntil = now.plusMinutes(15);
        }
    }

    public void clearLoginFailures() {
        failedLoginCount = 0;
        lockedUntil = null;
    }

    public void recordTotpFailure(LocalDateTime now) {
        totpFailedCount++;
        if (totpFailedCount >= 5) {
            lockedUntil = now.plusMinutes(15);
        }
    }

    public void clearTotpFailures() {
        totpFailedCount = 0;
    }

    public int getFailedLoginCount() {
        return failedLoginCount;
    }

    public LocalDateTime getLockedUntil() {
        return lockedUntil;
    }

    public int getTotpFailedCount() {
        return totpFailedCount;
    }
}
