package com.truereport.webhook;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

/** M5-04 delivery log; the due query feeds the dispatcher. */
public interface WebhookDeliveryRepository extends JpaRepository<WebhookDelivery, UUID> {

    boolean existsBySubscriptionIdAndEventId(UUID subscriptionId, String eventId);

    Page<WebhookDelivery> findBySubscriptionIdOrderByCreatedAtDesc(
            UUID subscriptionId, Pageable page);

    @Query("select d.id from WebhookDelivery d"
            + " where d.status = 'PENDING'"
            + " and (d.nextRetryAt is null or d.nextRetryAt <= :now)"
            + " order by d.createdAt asc, d.id asc")
    List<UUID> findDueIds(@Param("now") LocalDateTime now, Pageable page);
}
