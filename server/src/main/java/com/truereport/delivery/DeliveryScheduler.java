package com.truereport.delivery;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "truereport.delivery.worker-enabled", havingValue = "true", matchIfMissing = true)
public class DeliveryScheduler {

    private final DeliveryService service;
    private final DeliveryRequestRepository requests;

    public DeliveryScheduler(DeliveryService service, DeliveryRequestRepository requests) {
        this.service = service;
        this.requests = requests;
    }

    @Scheduled(fixedDelayString = "${truereport.delivery.worker-delay-ms:2000}")
    public void run() {
        for (var id :
                requests.findDueIds(
                        java.time.LocalDateTime.now(java.time.ZoneOffset.UTC),
                        org.springframework.data.domain.PageRequest.of(0, 50))) {
            service.deliver(id);
        }
    }
}
