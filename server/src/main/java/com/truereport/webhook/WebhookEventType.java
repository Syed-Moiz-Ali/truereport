package com.truereport.webhook;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * M5-04 webhook event catalogue (M5-enterprise §H): the domain events the
 * outbox writers emit and a subscription can select.
 *
 * <p>{@code PING} is the test-ping type sent by {@code POST /org/webhooks/{id}
 * /test}; it is never selectable at subscribe time. Event names are the wire
 * contract (also the {@code events} csv values), so they are stable strings.
 */
public final class WebhookEventType {

    public static final String JOB_CREATED = "JOB_CREATED";
    public static final String JOB_COMPLETED = "JOB_COMPLETED";
    public static final String JOB_APPROVED = "JOB_APPROVED";
    public static final String JOB_REJECTED = "JOB_REJECTED";
    public static final String REPORT_READY = "REPORT_READY";
    public static final String DELIVERY_SENT = "DELIVERY_SENT";
    public static final String INVOICE_ISSUED = "INVOICE_ISSUED";
    public static final String INVOICE_PAID = "INVOICE_PAID";
    public static final String SUBSCRIPTION_CHANGED = "SUBSCRIPTION_CHANGED";

    /** Test ping only - delivered, never subscribable. */
    public static final String PING = "PING";

    /** Subscribable catalogue in display order (insertion order kept). */
    public static final Set<String> SUBSCRIBABLE = java.util.Collections.unmodifiableSet(
            new LinkedHashSet<>(List.of(
                    JOB_CREATED, JOB_COMPLETED, JOB_APPROVED, JOB_REJECTED,
                    REPORT_READY, DELIVERY_SENT, INVOICE_ISSUED, INVOICE_PAID,
                    SUBSCRIPTION_CHANGED)));

    private WebhookEventType() {
    }
}
