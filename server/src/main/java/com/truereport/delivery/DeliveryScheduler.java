package com.truereport.delivery;

import com.truereport.shared.leases.WorkerLeaseService;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "truereport.delivery.worker-enabled", havingValue = "true", matchIfMissing = true)
public class DeliveryScheduler {

    /** M6-05 lease unit: one delivery tick per instance at a time. */
    static final String WORKER_LEASE = "delivery";

    private final DeliveryService service;
    private final DeliveryRequestRepository requests;
    private final WorkerLeaseService leases;

    public DeliveryScheduler(DeliveryService service, DeliveryRequestRepository requests,
                             WorkerLeaseService leases) {
        this.service = service;
        this.requests = requests;
        this.leases = leases;
    }

    @Scheduled(fixedDelayString = "${truereport.delivery.worker-delay-ms:2000}")
    public void run() {
        if (!leases.tryAcquire(WORKER_LEASE)) {
            return;
        }
        try {
            for (var id :
                    requests.findDueIds(
                            java.time.LocalDateTime.now(java.time.ZoneOffset.UTC),
                            org.springframework.data.domain.PageRequest.of(0, 50))) {
                service.deliver(id);
            }
        } finally {
            leases.release(WORKER_LEASE);
        }
    }
}
