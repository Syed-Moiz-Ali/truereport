package com.truereport.billing;

/**
 * M3-01: subscription lifecycle states (spec M3-billing §C/§D, CHECK in V174).
 *
 * <p>TRIALING (14d, no card) - ACTIVE (invoice issued/paid) - PAST_DUE
 * (unpaid at due date, 14d grace) - SUSPENDED (grace exhausted, decision #9
 * blocks new work) - CANCELLED (terminal platform action). Grace and trial
 * deadlines are timestamps on the subscription; the status stays PAST_DUE or
 * TRIALING until a scheduler or a platform action moves it.
 */
public enum SubscriptionStatus {

    TRIALING,
    ACTIVE,
    PAST_DUE,
    SUSPENDED,
    CANCELLED;

    /**
     * Explicit non-payment lock state. Decision #9's block applies while
     * SUSPENDED; a TRIALING/PAST_DUE row only blocks once its deadline has
     * passed (see {@link Subscription#isTrialExpired}/{@link Subscription#isGraceExpired}).
     */
    public boolean isSuspended() {
        return this == SUSPENDED;
    }

    /** CANCELLED is terminal: the platform action cannot be undone. */
    public boolean isTerminal() {
        return this == CANCELLED;
    }

    /**
     * M3-04: a settled payment moves PAST_DUE or SUSPENDED back to ACTIVE
     * (decision #9 - reactivation on payment resumes publishing, jobs and
     * users). ACTIVE/TRIALING need no reactivation and CANCELLED never moves.
     */
    public boolean isReactivatable() {
        return this == PAST_DUE || this == SUSPENDED;
    }
}
