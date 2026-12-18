package com.truereport.tenancy;

import com.truereport.shared.persistence.BaseEntity;
import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.util.UUID;

@Entity
@Table(name = "organisations")
public class Organisation extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "name", nullable = false, length = 200)
    private String name;

    @Column(name = "slug", nullable = false, length = 120)
    private String slug;

    @Column(name = "status", nullable = false, length = 32)
    private String status = "ACTIVE";

    @Column(name = "timezone", nullable = false, length = 64)
    private String timezone = "Asia/Dubai";

    @Column(name = "contact_email", length = 320)
    private String contactEmail;

    @Column(name = "billing_email", length = 320)
    private String billingEmail;

    /** L4-01: CSV subset of platform UI languages; null/blank = all enabled. */
    @Column(name = "enabled_languages", length = 120)
    private String enabledLanguages;

    /** L4-01: organisation default UI language; null = platform default. */
    @Column(name = "default_language", length = 16)
    private String defaultLanguage;

    /**
     * M4-01: organisation brand profile (ADR-4). Every field is nullable;
     * null means "inherit the platform default", so an unbranded
     * organisation renders exactly the TrueReport look.
     */
    @Column(name = "brand_name", length = 120)
    private String brandName;

    /** ObjectStorage key under the organisation prefix; never a public URL. */
    @Column(name = "logo_key", length = 255)
    private String logoKey;

    @JdbcTypeCode(SqlTypes.CHAR)
    @Column(name = "primary_color", length = 7)
    private String primaryColor;

    @JdbcTypeCode(SqlTypes.CHAR)
    @Column(name = "accent_color", length = 7)
    private String accentColor;

    @Column(name = "support_email", length = 320)
    private String supportEmail;

    /**
     * M7-04: the sales demo tenant. Excluded from billing meters and the
     * suspension sweep, and the only organisation the demo refresh may wipe.
     */
    @Column(name = "is_demo", nullable = false)
    private boolean isDemo;

    protected Organisation() {
    }

    public Organisation(String name, String slug) {
        this.name = name;
        this.slug = slug;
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

    public String getName() {
        return name;
    }

    public String getSlug() {
        return slug;
    }

    public String getStatus() {
        return status;
    }

    public String getTimezone() {
        return timezone;
    }

    public String getContactEmail() {
        return contactEmail;
    }

    public String getBillingEmail() {
        return billingEmail;
    }

    public String getEnabledLanguages() {
        return enabledLanguages;
    }

    public String getDefaultLanguage() {
        return defaultLanguage;
    }

    public void setName(String name) {
        this.name = name;
    }

    public void setSlug(String slug) {
        this.slug = slug;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public void setTimezone(String timezone) {
        this.timezone = timezone;
    }

    public void setContactEmail(String contactEmail) {
        this.contactEmail = contactEmail;
    }

    public void setBillingEmail(String billingEmail) {
        this.billingEmail = billingEmail;
    }

    public void setEnabledLanguages(String enabledLanguages) {
        this.enabledLanguages = enabledLanguages;
    }

    public void setDefaultLanguage(String defaultLanguage) {
        this.defaultLanguage = defaultLanguage;
    }

    public String getBrandName() {
        return brandName;
    }

    public void setBrandName(String brandName) {
        this.brandName = brandName;
    }

    public String getLogoKey() {
        return logoKey;
    }

    public void setLogoKey(String logoKey) {
        this.logoKey = logoKey;
    }

    public String getPrimaryColor() {
        return primaryColor;
    }

    public void setPrimaryColor(String primaryColor) {
        this.primaryColor = primaryColor;
    }

    public String getAccentColor() {
        return accentColor;
    }

    public void setAccentColor(String accentColor) {
        this.accentColor = accentColor;
    }

    public String getSupportEmail() {
        return supportEmail;
    }

    public void setSupportEmail(String supportEmail) {
        this.supportEmail = supportEmail;
    }

    public boolean isDemo() {
        return isDemo;
    }

    public void setDemo(boolean demo) {
        this.isDemo = demo;
    }
}
