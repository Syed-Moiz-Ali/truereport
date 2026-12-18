package com.truereport.billing;

import com.truereport.tenancy.OrganisationRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

/**
 * M3-02: usage meters (spec M3-billing §C/§E/§G.3). Every increment joins the
 * caller's transaction - the job-create transaction for jobs, the delivery-send
 * transaction for deliveries, the evidence-upload transaction for storage - so
 * a rolled-back action never leaves a counted meter (R-9).
 *
 * <p>Period rollover is lazy: the period key is the UTC calendar month start,
 * and reads/increments always target the current period's row. A new month is
 * therefore a new row starting at zero; no scheduler is needed here (M3-05 owns
 * the daily tick).
 */
@Service
public class UsageService {

    private final UsageCounterRepository counters;
    private final OrganisationRepository organisations;
    private final Clock clock;

    public UsageService(UsageCounterRepository counters, OrganisationRepository organisations,
                        Clock clock) {
        this.counters = counters;
        this.organisations = organisations;
        this.clock = clock;
    }

    /** First day of the current UTC month - the {@code period_start} key. */
    public LocalDate currentPeriodStart() {
        return LocalDate.now(clock).withDayOfMonth(1);
    }

    @Transactional(readOnly = true)
    public int jobsCreated(UUID organisationId) {
        return counters.findJobsCreated(organisationId, currentPeriodStart()).orElse(0);
    }

    @Transactional(readOnly = true)
    public int deliveriesSent(UUID organisationId) {
        return counters.findDeliveriesSent(organisationId, currentPeriodStart()).orElse(0);
    }

    @Transactional(readOnly = true)
    public long storageBytes(UUID organisationId) {
        return counters.findStorageBytes(organisationId, currentPeriodStart()).orElse(0L);
    }

    /** The current period's row (entity view; scalars above stay cache-safe). */
    @Transactional(readOnly = true)
    public Optional<UsageCounter> current(UUID organisationId) {
        return counters.findByOrganisationIdAndPeriodStart(organisationId, currentPeriodStart());
    }

    /** Job meter: one job was created; caller must already hold the create tx. */
    @Transactional
    public void incrementJobs(UUID organisationId) {
        increment(organisationId, 1, 0, 0);
    }

    /** Delivery meter (soft): one delivery was accepted by the provider. */
    @Transactional
    public void incrementDeliveries(UUID organisationId) {
        increment(organisationId, 0, 1, 0);
    }

    /** Storage meter (soft): bytes written to object storage for this org. */
    @Transactional
    public void addStorageBytes(UUID organisationId, long bytes) {
        if (bytes <= 0) {
            return;
        }
        increment(organisationId, 0, 0, bytes);
    }

    private void increment(UUID organisationId, int jobs, int deliveries, long storageBytes) {
        // M7-04 (§G.5): the demo tenant is excluded from every billing meter -
        // the flag, never the slug, decides. Real organisations are unaffected.
        if (organisations.existsByIdAndIsDemoTrue(organisationId)) {
            return;
        }
        LocalDate period = currentPeriodStart();
        LocalDateTime now = LocalDateTime.now(clock);
        counters.insertIfAbsent(organisationId, period, now);
        counters.increment(organisationId, period, jobs, deliveries, storageBytes, now);
    }
}
