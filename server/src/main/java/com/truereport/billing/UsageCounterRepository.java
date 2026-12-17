package com.truereport.billing;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

/**
 * M3-02 usage counters. Increments are atomic UPDATEs on the caller's
 * transaction (R-9) - never read-modify-write in Java, so concurrent creates
 * cannot lose counts.
 */
public interface UsageCounterRepository extends JpaRepository<UsageCounter, UsageCounterId> {

    Optional<UsageCounter> findByOrganisationIdAndPeriodStart(UUID organisationId,
                                                             LocalDate periodStart);

    /**
     * Scalar reads deliberately bypass the entity cache: the counter row is
     * updated by native SQL in this transaction, so a cached entity would
     * report the value from before the increment.
     */
    @Query("select u.jobsCreated from UsageCounter u"
            + " where u.organisationId = :organisationId and u.periodStart = :periodStart")
    Optional<Integer> findJobsCreated(@Param("organisationId") UUID organisationId,
                                      @Param("periodStart") LocalDate periodStart);

    @Query("select u.deliveriesSent from UsageCounter u"
            + " where u.organisationId = :organisationId and u.periodStart = :periodStart")
    Optional<Integer> findDeliveriesSent(@Param("organisationId") UUID organisationId,
                                         @Param("periodStart") LocalDate periodStart);

    @Query("select u.storageBytesSnapshot from UsageCounter u"
            + " where u.organisationId = :organisationId and u.periodStart = :periodStart")
    Optional<Long> findStorageBytes(@Param("organisationId") UUID organisationId,
                                    @Param("periodStart") LocalDate periodStart);

    /** Creates the period row without touching an existing one (concurrent-safe). */
    @Modifying
    @Query(value = "INSERT IGNORE INTO usage_counters"
            + " (organisation_id, period_start, jobs_created, deliveries_sent,"
            + " storage_bytes_snapshot, updated_at)"
            + " VALUES (:organisationId, :periodStart, 0, 0, 0, :updatedAt)",
            nativeQuery = true)
    int insertIfAbsent(@Param("organisationId") UUID organisationId,
                       @Param("periodStart") LocalDate periodStart,
                       @Param("updatedAt") LocalDateTime updatedAt);

    @Modifying
    @Query(value = "UPDATE usage_counters SET"
            + " jobs_created = jobs_created + :jobs,"
            + " deliveries_sent = deliveries_sent + :deliveries,"
            + " storage_bytes_snapshot = storage_bytes_snapshot + :storageBytes,"
            + " updated_at = :updatedAt"
            + " WHERE organisation_id = :organisationId AND period_start = :periodStart",
            nativeQuery = true)
    int increment(@Param("organisationId") UUID organisationId,
                  @Param("periodStart") LocalDate periodStart,
                  @Param("jobs") int jobs,
                  @Param("deliveries") int deliveries,
                  @Param("storageBytes") long storageBytes,
                  @Param("updatedAt") LocalDateTime updatedAt);
}
