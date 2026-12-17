package com.truereport.billing;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface SubscriptionEventRepository extends JpaRepository<SubscriptionEvent, UUID> {

    List<SubscriptionEvent> findBySubscriptionIdOrderByOccurredAtAsc(UUID subscriptionId);

    /** M3-02: once-per-period guard for USAGE_OVER_LIMIT. */
    boolean existsBySubscriptionIdAndEventTypeAndOccurredAtAfter(
            UUID subscriptionId, String eventType, java.time.LocalDateTime after);

    /** M3-05: per-offset dunning guard (the payload carries invoiceId + offsetDays). */
    List<SubscriptionEvent> findBySubscriptionIdAndEventType(UUID subscriptionId,
                                                            String eventType);
}
