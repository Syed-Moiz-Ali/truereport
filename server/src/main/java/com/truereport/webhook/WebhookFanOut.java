package com.truereport.webhook;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.outbox.OutboxEvent;
import com.truereport.shared.outbox.OutboxEventRepository;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

/**
 * M5-04: turns one due outbox event into per-subscription delivery rows
 * (M5-enterprise §C.3/§E). The event row is claimed with a pessimistic lock
 * in this transaction, so a crash rolls the claim back and the event stays
 * PENDING; marking it DONE and creating deliveries commit together.
 *
 * <p>Fan-out is idempotent: the (subscription_id, event_id) unique key makes a
 * re-run after a partial commit a no-op per subscription.
 */
@Service
public class WebhookFanOut {

    private final OutboxEventRepository outbox;
    private final WebhookSubscriptionRepository subscriptions;
    private final WebhookDeliveryRepository deliveries;
    private final ObjectMapper objectMapper;
    private final Clock clock;

    public WebhookFanOut(OutboxEventRepository outbox,
                         WebhookSubscriptionRepository subscriptions,
                         WebhookDeliveryRepository deliveries,
                         ObjectMapper objectMapper,
                         Clock clock) {
        this.outbox = outbox;
        this.subscriptions = subscriptions;
        this.deliveries = deliveries;
        this.objectMapper = objectMapper;
        this.clock = clock;
    }

    /** Fans out the oldest due event; false when the outbox is empty. */
    @Transactional
    public boolean fanOutNext() {
        List<OutboxEvent> claimed = outbox.findPendingForUpdate(
                LocalDateTime.now(clock), PageRequest.of(0, 1));
        if (claimed.isEmpty()) {
            return false;
        }
        OutboxEvent event = claimed.get(0);
        try {
            UUID organisationId = organisationId(event.getPayloadJson());
            if (organisationId != null) {
                for (WebhookSubscription subscription :
                        subscriptions.findByOrganisationIdAndActiveTrueOrderByCreatedAtAsc(
                                organisationId)) {
                    if (!subscription.subscribesTo(event.getEventType())) {
                        continue;
                    }
                    if (deliveries.existsBySubscriptionIdAndEventId(
                            subscription.getId(), event.getId())) {
                        continue;
                    }
                    deliveries.save(new WebhookDelivery(subscription.getId(), event.getId(),
                            event.getEventType(), event.getPayloadJson()));
                }
            }
            event.done();
        } catch (RuntimeException exception) {
            event.failed(exception.getMessage());
        }
        outbox.save(event);
        return true;
    }

    private UUID organisationId(String payloadJson) {
        try {
            JsonNode node = objectMapper.readTree(payloadJson);
            String value = node.path("organisationId").asText(null);
            return value == null || value.isBlank() ? null : UUID.fromString(value);
        } catch (Exception exception) {
            throw new IllegalStateException("Outbox payload is not valid JSON", exception);
        }
    }
}
