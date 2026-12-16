package com.truereport.shared.taxonomy;

import java.util.List;

/**
 * M2-02 canonical delivery statuses: the values actually assigned by
 * {@code DeliveryRequestEntity} / {@code DeliveryAttempt} code
 * (harvested). SENDING appears only in the {@code delivery_attempts}
 * CHECK constraint (V12) and is assigned by no code path
 * ({@code markSending} assigns QUEUED) — deliberately excluded.
 */
public final class DeliveryStatuses {

    public static final String QUEUED = "QUEUED";
    public static final String SENT = "SENT";
    public static final String DELIVERED = "DELIVERED";
    public static final String FAILED = "FAILED";
    public static final String RETRY_PENDING = "RETRY_PENDING";
    public static final String DEAD_LETTER = "DEAD_LETTER";

    public static final List<String> ALL = List.of(
            QUEUED, SENT, DELIVERED, FAILED, RETRY_PENDING, DEAD_LETTER);

    private DeliveryStatuses() {
    }
}
