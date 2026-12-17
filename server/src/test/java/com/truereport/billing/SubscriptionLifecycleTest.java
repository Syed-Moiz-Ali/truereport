package com.truereport.billing;

import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M3-01: pure trial/grace math and status helpers (spec M3-billing §C/§G.4/§G.5).
 * No Spring, no clock - boundaries are pinned exactly.
 */
class SubscriptionLifecycleTest {

    private static final LocalDateTime NOW = LocalDateTime.of(2026, 12, 17, 10, 0);

    @Test
    void trialAndGraceAreFourteenDays() {
        assertEquals(14, SubscriptionLifecycle.TRIAL_DAYS);
        assertEquals(14, SubscriptionLifecycle.GRACE_DAYS);
        assertEquals(NOW.plusDays(14), SubscriptionLifecycle.trialEnd(NOW));
        assertEquals(NOW.plusDays(14), SubscriptionLifecycle.graceEnd(NOW));
    }

    @Test
    void expiryIsInclusiveAtTheDeadlineAndNullSafe() {
        assertFalse(SubscriptionLifecycle.expired(NOW.plusNanos(1), NOW));
        assertTrue(SubscriptionLifecycle.expired(NOW, NOW), "the deadline instant counts");
        assertTrue(SubscriptionLifecycle.expired(NOW.minusSeconds(1), NOW));
        assertFalse(SubscriptionLifecycle.expired(null, NOW), "no deadline never expires");
        assertFalse(SubscriptionLifecycle.expired(NOW, null), "no clock never expires");
    }

    @Test
    void statusHelpers() {
        assertTrue(SubscriptionStatus.SUSPENDED.isSuspended());
        for (SubscriptionStatus status : SubscriptionStatus.values()) {
            if (status != SubscriptionStatus.SUSPENDED) {
                assertFalse(status.isSuspended(), status.name());
            }
        }
        assertTrue(SubscriptionStatus.CANCELLED.isTerminal());
        for (SubscriptionStatus status : SubscriptionStatus.values()) {
            if (status != SubscriptionStatus.CANCELLED) {
                assertFalse(status.isTerminal(), status.name());
            }
        }
    }

    private Subscription subscription(SubscriptionStatus status, LocalDateTime trialEndsAt,
                                      LocalDateTime graceEndsAt) {
        return new Subscription(UUID.randomUUID(), UUID.randomUUID(), status,
                NOW.minusDays(10), NOW.plusDays(5), trialEndsAt, graceEndsAt);
    }

    @Test
    void trialExpiryOnlyAppliesToTrialing() {
        Subscription trial = subscription(SubscriptionStatus.TRIALING, NOW.minusDays(1), null);
        assertTrue(trial.isTrialExpired(NOW));
        assertFalse(trial.isTrialExpired(NOW.minusDays(2)));
        assertFalse(subscription(SubscriptionStatus.ACTIVE, NOW.minusDays(1), null)
                .isTrialExpired(NOW), "ACTIVE ignores the trial deadline");
        assertFalse(subscription(SubscriptionStatus.TRIALING, null, null)
                .isTrialExpired(NOW), "no deadline never expires");
    }

    @Test
    void graceExpiryOnlyAppliesToPastDue() {
        Subscription pastDue = subscription(SubscriptionStatus.PAST_DUE, null, NOW.minusDays(1));
        assertTrue(pastDue.isGraceExpired(NOW));
        assertFalse(pastDue.isGraceExpired(NOW.minusDays(2)));
        assertFalse(subscription(SubscriptionStatus.SUSPENDED, null, NOW.minusDays(1))
                .isGraceExpired(NOW), "already SUSPENDED - grace is history");
        assertFalse(subscription(SubscriptionStatus.PAST_DUE, null, null)
                .isGraceExpired(NOW), "no grace deadline never expires");
    }
}
