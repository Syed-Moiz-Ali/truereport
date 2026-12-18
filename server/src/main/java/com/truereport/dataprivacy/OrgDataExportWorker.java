package com.truereport.dataprivacy;

import com.truereport.shared.leases.WorkerLeaseService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * M6-09 export worker: drains the QUEUED export jobs under the M6-05
 * {@code data-export} lease, so two API instances never build the same bundle.
 * Disabled by {@code truereport.data-rights.worker-enabled} in tests that drive
 * {@link OrgDataExportService#processNextQueued()} directly.
 */
@Component
public class OrgDataExportWorker {

    private static final int MAX_PER_TICK = 5;

    private final OrgDataExportService exports;
    private final WorkerLeaseService leases;
    private final boolean enabled;

    public OrgDataExportWorker(OrgDataExportService exports, WorkerLeaseService leases,
                               @Value("${truereport.data-rights.worker-enabled:true}")
                               boolean enabled) {
        this.exports = exports;
        this.leases = leases;
        this.enabled = enabled;
    }

    @Scheduled(fixedDelayString = "${truereport.data-rights.export-poll-ms:15000}")
    public void tick() {
        if (!enabled) {
            return;
        }
        if (!leases.tryAcquire(OrgDataExportService.WORKER_LEASE)) {
            return;
        }
        try {
            for (int processed = 0; processed < MAX_PER_TICK; processed++) {
                if (!exports.processNextQueued()) {
                    return;
                }
            }
        } finally {
            leases.release(OrgDataExportService.WORKER_LEASE);
        }
    }
}
