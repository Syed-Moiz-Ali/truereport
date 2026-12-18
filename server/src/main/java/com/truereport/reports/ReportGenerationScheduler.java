package com.truereport.reports;

import com.truereport.shared.leases.WorkerLeaseService;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "truereport.report.worker-enabled", havingValue = "true", matchIfMissing = true)
public class ReportGenerationScheduler {

    /** M6-05 lease unit: one report-generation tick per instance at a time. */
    static final String WORKER_LEASE = "report-generation";

    private final ReportGenerationService service;
    private final WorkerLeaseService leases;

    public ReportGenerationScheduler(ReportGenerationService service, WorkerLeaseService leases) {
        this.service = service;
        this.leases = leases;
    }

    @Scheduled(fixedDelayString = "${truereport.report.worker-delay-ms:2000}")
    public void run() {
        if (!leases.tryAcquire(WORKER_LEASE)) {
            return;
        }
        try {
            service.poll();
        } finally {
            leases.release(WORKER_LEASE);
        }
    }
}
