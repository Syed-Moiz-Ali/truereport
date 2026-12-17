package com.truereport.identity;

import com.truereport.shared.persistence.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M5-01: per-organisation OIDC SSO configuration (M5-enterprise §D, V178).
 *
 * <p>One IdP per organisation in v1, so the organisation id is the primary
 * key. The client secret is stored only as AES-GCM ciphertext produced by
 * {@code SecretCipher}; it is never exposed by the API (the DTO carries a
 * fixed mask). {@code enabled} defaults to false: a stored config is inert
 * until a platform OWNER enables it, and the login flow (M5-09) must check
 * both {@code enabled} and {@code disabledAt} before starting a chase.
 */
@Entity
@Table(name = "organisation_sso_configs")
public class OrganisationSsoConfig extends BaseEntity {

    public static final String PROVIDER_OIDC = "OIDC";

    @Id
    @Column(name = "organisation_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationId;

    @Column(name = "provider_type", nullable = false, length = 24)
    private String providerType = PROVIDER_OIDC;

    @Column(name = "issuer_url", nullable = false, length = 255)
    private String issuerUrl;

    @Column(name = "client_id", nullable = false, length = 190)
    private String clientId;

    /** Ciphertext only (SecretCipher); never logged, serialized or audited. */
    @Column(name = "client_secret_enc", columnDefinition = "VARBINARY(512)")
    private byte[] clientSecretEnc;

    /** Space-delimited OIDC scopes; NULL means the service default. */
    @Column(name = "scopes", length = 255)
    private String scopes;

    @Column(name = "enabled", nullable = false)
    private boolean enabled;

    /** v1 keeps this false; the column exists so M5-09 can honour the rule. */
    @Column(name = "jit_provisioning", nullable = false)
    private boolean jitProvisioning;

    @Column(name = "disabled_at")
    private LocalDateTime disabledAt;

    @Column(name = "created_by", columnDefinition = "BINARY(16)")
    private UUID createdBy;

    protected OrganisationSsoConfig() {
    }

    public OrganisationSsoConfig(UUID organisationId, UUID createdBy) {
        this.organisationId = organisationId;
        this.createdBy = createdBy;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public String getProviderType() {
        return providerType;
    }

    public String getIssuerUrl() {
        return issuerUrl;
    }

    public String getClientId() {
        return clientId;
    }

    public byte[] getClientSecretEnc() {
        return clientSecretEnc;
    }

    public String getScopes() {
        return scopes;
    }

    public boolean isEnabled() {
        return enabled;
    }

    public boolean isJitProvisioning() {
        return jitProvisioning;
    }

    public LocalDateTime getDisabledAt() {
        return disabledAt;
    }

    public UUID getCreatedBy() {
        return createdBy;
    }

    public void setIssuerUrl(String issuerUrl) {
        this.issuerUrl = issuerUrl;
    }

    public void setClientId(String clientId) {
        this.clientId = clientId;
    }

    public void setClientSecretEnc(byte[] clientSecretEnc) {
        this.clientSecretEnc = clientSecretEnc;
    }

    public void setScopes(String scopes) {
        this.scopes = scopes;
    }

    public void setEnabled(boolean enabled) {
        this.enabled = enabled;
    }

    public void setJitProvisioning(boolean jitProvisioning) {
        this.jitProvisioning = jitProvisioning;
    }

    public void setDisabledAt(LocalDateTime disabledAt) {
        this.disabledAt = disabledAt;
    }
}
