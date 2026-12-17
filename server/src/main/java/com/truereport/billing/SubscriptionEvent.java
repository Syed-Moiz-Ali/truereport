package com.truereport.billing;

import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M3-01: append-only subscription transition trail (spec M3-billing §D/§H).
 * No update or delete path exists; rows are written in the same transaction as
 * the state change they describe (M3-05/M3-07 add the remaining event types).
 */
@Entity
@Table(name = "subscription_events")
public class SubscriptionEvent {

    public static final String SUBSCRIPTION_STARTED = "SUBSCRIPTION_STARTED";

    /** §H: raised once per period when a meter crosses its limit (soft and replay). */
    public static final String USAGE_OVER_LIMIT = "USAGE_OVER_LIMIT";

    /** §H: invoice lifecycle trail (M3-03). */
    public static final String INVOICE_ISSUED = "INVOICE_ISSUED";
    public static final String INVOICE_PAID = "INVOICE_PAID";
    public static final String INVOICE_VOID = "INVOICE_VOID";

    /** §H lifecycle transitions written by the M3-04 sweep and payment reactivation. */
    public static final String PAST_DUE = "PAST_DUE";
    public static final String SUSPENDED = "SUSPENDED";
    public static final String REACTIVATED = "REACTIVATED";

    /**
     * M3-05 §H scheduler trail: a paid period ended and the next one started
     * (period advanced, next-period DRAFT minted, meter key seeded).
     */
    public static final String PERIOD_ROLLED_OVER = "PERIOD_ROLLED_OVER";

    /** M3-05 §G.5: one reminder email per invoice per configured offset (1/7/13). */
    public static final String DUNNING_REMINDER = "DUNNING_REMINDER";

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "subscription_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID subscriptionId;

    @Column(name = "event_type", nullable = false, length = 40)
    private String eventType;

    @Column(name = "payload_json", columnDefinition = "TEXT")
    private String payloadJson;

    @Column(name = "occurred_at", nullable = false)
    private LocalDateTime occurredAt;

    protected SubscriptionEvent() {
    }

    public SubscriptionEvent(UUID subscriptionId, String eventType, String payloadJson,
                             LocalDateTime occurredAt) {
        this.subscriptionId = subscriptionId;
        this.eventType = eventType;
        this.payloadJson = payloadJson;
        this.occurredAt = occurredAt;
    }

    /**
     * Trial start event. The payload interpolates only internal constants
     * (plan code from the catalogue, enum name), never user input.
     */
    public static SubscriptionEvent started(UUID subscriptionId, String planCode,
                                            LocalDateTime occurredAt) {
        return new SubscriptionEvent(subscriptionId, SUBSCRIPTION_STARTED,
                "{\"planCode\":\"" + planCode + "\",\"status\":\""
                        + SubscriptionStatus.TRIALING.name() + "\"}",
                occurredAt);
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    /**
     * Overage flag (§C/§H). Values are an enum name, the seeded plan code and
     * numbers - never user input, so the JSON is built by interpolation.
     */
    public static SubscriptionEvent usageOverLimit(UUID subscriptionId, String meter,
                                                  long used, long limit, String planCode,
                                                  LocalDateTime occurredAt) {
        return new SubscriptionEvent(subscriptionId, USAGE_OVER_LIMIT,
                "{\"meter\":\"" + meter + "\",\"used\":" + used + ",\"limit\":" + limit
                        + ",\"planCode\":\"" + planCode + "\"}",
                occurredAt);
    }

    /**
     * M3-04: TRIALING/ACTIVE -> PAST_DUE. Values are enum names and a timestamp,
     * never user input, so the JSON is built by interpolation.
     */
    public static SubscriptionEvent pastDue(UUID subscriptionId, SubscriptionStatus from,
                                            LocalDateTime graceEndsAt,
                                            LocalDateTime occurredAt) {
        return new SubscriptionEvent(subscriptionId, PAST_DUE,
                "{\"from\":\"" + from.name() + "\",\"to\":\""
                        + SubscriptionStatus.PAST_DUE.name() + "\",\"graceEndsAt\":\""
                        + graceEndsAt + "\"}",
                occurredAt);
    }

    /** M3-04: PAST_DUE -> SUSPENDED (grace exhausted, decision #9 blocks new work). */
    public static SubscriptionEvent suspended(UUID subscriptionId,
                                              LocalDateTime occurredAt) {
        return new SubscriptionEvent(subscriptionId, SUSPENDED,
                "{\"from\":\"" + SubscriptionStatus.PAST_DUE.name() + "\",\"to\":\""
                        + SubscriptionStatus.SUSPENDED.name() + "\"}",
                occurredAt);
    }

    /** M3-04: PAST_DUE/SUSPENDED -> ACTIVE after a payment settled the balance. */
    public static SubscriptionEvent reactivated(UUID subscriptionId, SubscriptionStatus from,
                                                LocalDateTime occurredAt) {
        return new SubscriptionEvent(subscriptionId, REACTIVATED,
                "{\"from\":\"" + from.name() + "\",\"to\":\""
                        + SubscriptionStatus.ACTIVE.name() + "\"}",
                occurredAt);
    }

    /**
     * M3-05: ACTIVE period ended -> next period. Values are ids, ISO dates and
     * enum-free internal data, never user input, so the JSON is interpolated.
     */
    public static SubscriptionEvent periodRolledOver(UUID subscriptionId, UUID organisationId,
                                                     java.time.LocalDate periodStart,
                                                     java.time.LocalDate periodEnd,
                                                     LocalDateTime occurredAt) {
        return new SubscriptionEvent(subscriptionId, PERIOD_ROLLED_OVER,
                "{\"organisationId\":\"" + organisationId + "\",\"periodStart\":\""
                        + periodStart + "\",\"periodEnd\":\"" + periodEnd + "\"}",
                occurredAt);
    }

    /** M3-05: one dunning reminder for an invoice at the given day offset. */
    public static SubscriptionEvent dunningReminder(UUID subscriptionId, UUID invoiceId,
                                                    String invoiceNumber, int offsetDays,
                                                    LocalDateTime occurredAt) {
        // offsetDays first and invoiceId next: the pair is the scheduler's
        // exactly-once marker, so the two fields stay adjacent in the payload.
        return new SubscriptionEvent(subscriptionId, DUNNING_REMINDER,
                "{\"offsetDays\":" + offsetDays + ",\"invoiceId\":\"" + invoiceId
                        + "\",\"invoiceNumber\":\"" + invoiceNumber + "\"}",
                occurredAt);
    }

    public UUID getId() {
        return id;
    }

    public UUID getSubscriptionId() {
        return subscriptionId;
    }

    public String getEventType() {
        return eventType;
    }

    public String getPayloadJson() {
        return payloadJson;
    }

    public LocalDateTime getOccurredAt() {
        return occurredAt;
    }
}
