package com.truereport.billing;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M3-02: per-organisation, per-period usage row (spec M3-billing §D
 * {@code usage_counters}; PK(organisation_id, period_start)).
 *
 * <p>Rows are upserted and incremented in the caller's transaction (job create,
 * delivery send, evidence upload) by {@link UsageService} - this entity exists
 * for reads and for that upsert, never for COUNT(*)-style recomputation. A new
 * period is simply a new key: reading or incrementing the current period is the
 * rollover (no scheduler needed here; M3-05 owns the daily tick).
 */
@Entity
@Table(name = "usage_counters")
@IdClass(UsageCounterId.class)
public class UsageCounter {

    @Id
    @Convert(disableConversion = true)
    @Column(name = "organisation_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationId;

    @Id
    @Column(name = "period_start", nullable = false)
    private LocalDate periodStart;

    @Column(name = "jobs_created", nullable = false)
    private int jobsCreated;

    @Column(name = "deliveries_sent", nullable = false)
    private int deliveriesSent;

    @Column(name = "storage_bytes_snapshot", nullable = false)
    private long storageBytesSnapshot;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    protected UsageCounter() {
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public LocalDate getPeriodStart() {
        return periodStart;
    }

    public int getJobsCreated() {
        return jobsCreated;
    }

    public int getDeliveriesSent() {
        return deliveriesSent;
    }

    public long getStorageBytesSnapshot() {
        return storageBytesSnapshot;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }
}
