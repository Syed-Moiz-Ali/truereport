package com.truereport.webhook;

import com.truereport.shared.leases.WorkerLeaseService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.domain.PageRequest;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M5-04 webhook worker (M5-enterprise §H {@code WebhookDeliverer}, 30s tick):
 * fans pending outbox events out to matching subscriptions, then attempts due
 * deliveries. Toggled like the M3 schedulers
 * ({@code WEBHOOK_WORKER_ENABLED}); each unit of work is a separate bean call
 * so its transaction applies. The M6-05 worker lease
 * {@value #WORKER_LEASE} keeps a second instance from running the same tick;
 * the per-item claims stay the exactly-once boundary.
 */
@Component
@ConditionalOnProperty(name = "truereport.webhook.worker-enabled",
        havingValue = "true", matchIfMissing = true)
public class WebhookDispatcher {

    /** M6-05 lease unit: one dispatcher tick per instance at a time. */
    static final String WORKER_LEASE = "webhook-dispatch";

    private final WebhookFanOut fanOut;
    private final WebhookDeliveryWorker deliveryWorker;
    private final WebhookDeliveryRepository deliveries;
    private final WorkerLeaseService leases;
    private final Clock clock;
    private final int batchSize;

    public WebhookDispatcher(WebhookFanOut fanOut,
                             WebhookDeliveryWorker deliveryWorker,
                             WebhookDeliveryRepository deliveries,
                             WorkerLeaseService leases,
                             Clock clock,
                             @Value("${truereport.webhook.batch-size:50}") int batchSize) {
        this.fanOut = fanOut;
        this.deliveryWorker = deliveryWorker;
        this.deliveries = deliveries;
        this.leases = leases;
        this.clock = clock;
        this.batchSize = batchSize;
    }

    @Scheduled(fixedDelayString = "${truereport.webhook.worker-delay-ms:30000}")
    public void run() {
        if (!leases.tryAcquire(WORKER_LEASE)) {
            return;
        }
        try {
            for (int i = 0; i < batchSize && fanOut.fanOutNext(); i++) {
                // keep fanning out until the outbox is drained or the batch is full
            }
            for (UUID id : deliveries.findDueIds(
                    LocalDateTime.now(clock), PageRequest.of(0, batchSize))) {
                deliveryWorker.deliver(id);
            }
        } finally {
            leases.release(WORKER_LEASE);
        }
    }
}
