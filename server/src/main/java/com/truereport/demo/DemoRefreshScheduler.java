package com.truereport.demo;

import com.truereport.shared.leases.WorkerLeaseService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.Duration;

/**
 * M7-04: weekly demo-org refresh (M7-go-to-market §H). Off by default
 * ({@code truereport.demo.refresh.enabled}, env {@code DEMO_REFRESH_ENABLED});
 * the cron is configurable ({@code truereport.demo.refresh.cron}, default
 * Monday 03:00 server time). Uses the M6-05 worker lease so only one API
 * instance refreshes, and never lets a failure escape the scheduler thread -
 * the next tick retries.
 */
@Component
public class DemoRefreshScheduler {

    private static final Logger LOG = LoggerFactory.getLogger(DemoRefreshScheduler.class);

    /** M6-05 lease unit: one demo refresh at a time across instances. */
    static final String WORKER_LEASE = "demo-refresh";

    /** The refresh is not safe to overlap, so the lease outlives the default TTL. */
    static final Duration LEASE_TTL = Duration.ofHours(1);

    private final DemoOrgService demo;
    private final WorkerLeaseService leases;
    private final boolean enabled;

    public DemoRefreshScheduler(DemoOrgService demo,
                                WorkerLeaseService leases,
                                @Value("${truereport.demo.refresh.enabled:false}")
                                boolean enabled) {
        this.demo = demo;
        this.leases = leases;
        this.enabled = enabled;
    }

    @Scheduled(cron = "${truereport.demo.refresh.cron:0 0 3 * * MON}")
    public void scheduled() {
        if (!enabled) {
            return;
        }
        try {
            // Longer than the default lease TTL: a wipe-and-reseed must never
            // overlap a second instance (unlike the idempotent workers).
            if (!leases.tryAcquire(WORKER_LEASE, LEASE_TTL)) {
                return;
            }
            try {
                var result = demo.refresh();
                LOG.info("Demo refresh finished: org {}, {} jobs, {} report versions",
                        result.organisationId(), result.jobs(), result.reportVersions());
            } finally {
                leases.release(WORKER_LEASE);
            }
        } catch (RuntimeException exception) {
            LOG.warn("Demo refresh failed: {}", exception.getMessage(), exception);
        }
    }
}
