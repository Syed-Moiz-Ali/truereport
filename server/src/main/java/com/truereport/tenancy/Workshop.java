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
@Table(name = "workshops")
public class Workshop extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "name", nullable = false, length = 200)
    private String name;

    @Column(name = "status", nullable = false, length = 32)
    private String status = "ACTIVE";

    @Column(name = "branch_name", length = 200)
    private String branchName;

    @Column(name = "timezone", nullable = false, length = 64)
    private String timezone = "Asia/Dubai";

    @Column(name = "contact_email", length = 320)
    private String contactEmail;

    @Column(name = "organisation_id", columnDefinition = "BINARY(16)")
    private UUID organisationId;

    /** JC-04 branch switch: technicians may create jobs in this branch. */
    @Column(name = "technician_create_jobs", nullable = false)
    private boolean technicianCreateJobs = true;

    protected Workshop() {
    }

    public Workshop(String name) {
        this.name = name;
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

    public String getStatus() {
        return status;
    }

    public String getBranchName() {
        return branchName;
    }

    public String getTimezone() {
        return timezone;
    }

    public String getContactEmail() {
        return contactEmail;
    }

    public void setName(String name) {
        this.name = name;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public void setBranchName(String branchName) {
        this.branchName = branchName;
    }

    public void setTimezone(String timezone) {
        this.timezone = timezone;
    }

    public void setContactEmail(String contactEmail) {
        this.contactEmail = contactEmail;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public void setOrganisationId(UUID organisationId) {
        this.organisationId = organisationId;
    }

    public boolean isTechnicianCreateJobs() {
        return technicianCreateJobs;
    }

    public void setTechnicianCreateJobs(boolean technicianCreateJobs) {
        this.technicianCreateJobs = technicianCreateJobs;
    }
}
