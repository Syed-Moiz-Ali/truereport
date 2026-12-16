package com.truereport.tenancy;

import com.truereport.shared.persistence.BaseEntity;
import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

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
}
