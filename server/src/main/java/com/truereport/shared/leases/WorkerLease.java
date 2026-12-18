package com.truereport.shared.leases;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import java.time.LocalDateTime;

/**
 * M6-05: one row per worker unit in {@code worker_leases} (V185). The row is
 * the mutual-exclusion token between API instances - acquisition, renewal and
 * release are conditional bulk updates in {@link WorkerLeaseRepository}, so
 * the entity itself is only ever inserted (first tick of a worker on a fresh
 * schema). {@code holder_id} is a random UUID per JVM
 * ({@link WorkerLeaseService}); {@code version} is bumped by every update.
 */
@Entity
@Table(name = "worker_leases")
public class WorkerLease {

    @Id
    @Column(name = "lease_name", length = 100, nullable = false)
    private String leaseName;

    @Column(name = "holder_id", length = 36, nullable = false)
    private String holderId;

    @Column(name = "acquired_at", nullable = false)
    private LocalDateTime acquiredAt;

    @Column(name = "expires_at", nullable = false)
    private LocalDateTime expiresAt;

    @Column(name = "heartbeat_at", nullable = false)
    private LocalDateTime heartbeatAt;

    @Version
    @Column(name = "version", nullable = false)
    private int version;

    protected WorkerLease() {
    }

    WorkerLease(String leaseName, String holderId, LocalDateTime now, LocalDateTime expiresAt) {
        this.leaseName = leaseName;
        this.holderId = holderId;
        this.acquiredAt = now;
        this.expiresAt = expiresAt;
        this.heartbeatAt = now;
    }

    public String getLeaseName() {
        return leaseName;
    }

    public String getHolderId() {
        return holderId;
    }

    public LocalDateTime getAcquiredAt() {
        return acquiredAt;
    }

    public LocalDateTime getExpiresAt() {
        return expiresAt;
    }

    public LocalDateTime getHeartbeatAt() {
        return heartbeatAt;
    }

    public int getVersion() {
        return version;
    }
}
