package com.truereport.billing;

import java.time.LocalDateTime;

/**
 * M3-01: pure lifecycle math (spec M3-billing §C/§G.4/§G.5). Trial and grace
 * lengths are fixed by the spec, not configuration, so later cards (dunning
 * M3-05, enforcement M3-04) share one source of truth instead of re-deriving
 * dates.
 */
public final class SubscriptionLifecycle {

    /** §C: 14-day trial, no card (manual invoicing model). */
    public static final int TRIAL_DAYS = 14;

    /** §G.5: 14 days of grace from the invoice due date while PAST_DUE. */
    public static final int GRACE_DAYS = 14;

    private SubscriptionLifecycle() {
    }

    public static LocalDateTime trialEnd(LocalDateTime startedAt) {
        return startedAt.plusDays(TRIAL_DAYS);
    }

    public static LocalDateTime graceEnd(LocalDateTime dueAt) {
        return dueAt.plusDays(GRACE_DAYS);
    }

    /** True when a deadline exists and has been reached (the deadline instant counts). */
    public static boolean expired(LocalDateTime deadline, LocalDateTime now) {
        return deadline != null && now != null && !now.isBefore(deadline);
    }
}
