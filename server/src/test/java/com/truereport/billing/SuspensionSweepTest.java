package com.truereport.billing;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.leases.WorkerLeaseService;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.transaction.PlatformTransactionManager;

import java.time.Clock;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static org.mockito.Mockito.when;

/**
 * M3-04: the suspension sweep's state machine with a fixed clock and mocked
 * repositories - trial expiry starts grace, grace expiry suspends, live rows
 * are untouched, a re-run writes no duplicate events, CANCELLED is never
 * selected and the property toggle disables the scheduled tick.
 */
class SuspensionSweepTest {

    private static final LocalDateTime NOW = LocalDateTime.of(2026, 12, 17, 12, 0);
    private static final Clock CLOCK =
            Clock.fixed(NOW.toInstant(ZoneOffset.UTC), ZoneOffset.UTC);
    private static final UUID ORG = UUID.randomUUID();
    private static final UUID PLAN = UUID.randomUUID();

    private SubscriptionRepository subscriptions;
    private SubscriptionEventRepository events;
    private OrganisationRepository organisations;
    private FieldAuditService audit;
    private WorkerLeaseService leases;
    private SuspensionSweep sweep;

    @BeforeEach
    void setUp() {
        subscriptions = mock(SubscriptionRepository.class);
        events = mock(SubscriptionEventRepository.class);
        organisations = mock(OrganisationRepository.class);
        audit = mock(FieldAuditService.class);
        leases = mock(WorkerLeaseService.class);
        when(leases.tryAcquire(anyString())).thenReturn(true);
        sweep = new SuspensionSweep(subscriptions, events, organisations, audit,
                mock(PlatformTransactionManager.class), CLOCK, leases, true);
    }

    private static Subscription subscription(SubscriptionStatus status,
                                             LocalDateTime trialEnd,
                                             LocalDateTime graceEnd) {
        return new Subscription(ORG, PLAN, status, NOW.minusDays(30), NOW.minusDays(1),
                trialEnd, graceEnd);
    }

    @Test
    void anExpiredTrialStartsGraceAndRecordsOneEvent() {
        Subscription expired = subscription(SubscriptionStatus.TRIALING, NOW.minusDays(1), null);
        when(subscriptions.findByStatus(SubscriptionStatus.TRIALING))
                .thenReturn(List.of(expired));
        when(subscriptions.findByStatus(SubscriptionStatus.PAST_DUE))
                .thenReturn(List.of(expired));

        SuspensionSweep.SweepResult result = sweep.runOnce();

        assertEquals(1, result.movedToPastDue());
        assertEquals(0, result.suspended());
        assertEquals(SubscriptionStatus.PAST_DUE, expired.getStatus());
        assertEquals(expired.getTrialEndsAt().plusDays(SubscriptionLifecycle.GRACE_DAYS),
                expired.getGraceEndsAt());
        ArgumentCaptor<SubscriptionEvent> event = ArgumentCaptor.forClass(SubscriptionEvent.class);
        verify(events).save(event.capture());
        assertEquals(SubscriptionEvent.PAST_DUE, event.getValue().getEventType());
        assertTrue(event.getValue().getPayloadJson().contains("\"from\":\"TRIALING\""));
        assertTrue(event.getValue().getPayloadJson().contains("\"to\":\"PAST_DUE\""));
        verify(audit).recordActor(any(), eq(SuspensionSweep.SYSTEM_ACTOR),
                eq("SUBSCRIPTION_PAST_DUE"), eq("SUBSCRIPTION"), any(), any(),
                eq("trial expired"), eq(ORG), any());
    }

    @Test
    void anExhaustedGraceSuspends() {
        Subscription inGrace = subscription(SubscriptionStatus.PAST_DUE,
                NOW.minusDays(20), NOW.minusMinutes(1));
        when(subscriptions.findByStatus(SubscriptionStatus.TRIALING)).thenReturn(List.of());
        when(subscriptions.findByStatus(SubscriptionStatus.PAST_DUE))
                .thenReturn(List.of(inGrace));

        SuspensionSweep.SweepResult result = sweep.runOnce();

        assertEquals(1, result.suspended());
        assertEquals(SubscriptionStatus.SUSPENDED, inGrace.getStatus());
        ArgumentCaptor<SubscriptionEvent> event = ArgumentCaptor.forClass(SubscriptionEvent.class);
        verify(events).save(event.capture());
        assertEquals(SubscriptionEvent.SUSPENDED, event.getValue().getEventType());
        verify(audit).recordActor(any(), eq(SuspensionSweep.SYSTEM_ACTOR),
                eq("SUBSCRIPTION_SUSPENDED"), eq("SUBSCRIPTION"), any(), any(),
                eq("grace exhausted"), eq(ORG), any());
    }

    @Test
    void liveRowsAreUntouched() {
        Subscription trial = subscription(SubscriptionStatus.TRIALING, NOW.plusDays(3), null);
        Subscription grace = subscription(SubscriptionStatus.PAST_DUE,
                NOW.minusDays(20), NOW.plusDays(3));
        when(subscriptions.findByStatus(SubscriptionStatus.TRIALING))
                .thenReturn(List.of(trial));
        when(subscriptions.findByStatus(SubscriptionStatus.PAST_DUE))
                .thenReturn(List.of(grace));

        SuspensionSweep.SweepResult result = sweep.runOnce();

        assertEquals(new SuspensionSweep.SweepResult(0, 0), result);
        assertEquals(SubscriptionStatus.TRIALING, trial.getStatus());
        assertEquals(SubscriptionStatus.PAST_DUE, grace.getStatus());
        verify(subscriptions, never()).save(any());
        verifyNoInteractions(events);
        verifyNoInteractions(audit);
    }

    @Test
    void aLateSweepMovesTrialThroughGraceToSuspendedInOnePass() {
        // Re-querying PAST_DUE after phase one sees the flushed update, so a
        // sweep that runs long after both deadlines still converges in one pass.
        Subscription stale = subscription(SubscriptionStatus.TRIALING, NOW.minusDays(30), null);
        when(subscriptions.findByStatus(SubscriptionStatus.TRIALING))
                .thenReturn(List.of(stale));
        when(subscriptions.findByStatus(SubscriptionStatus.PAST_DUE))
                .thenReturn(List.of(stale));

        SuspensionSweep.SweepResult result = sweep.runOnce();

        assertEquals(1, result.movedToPastDue());
        assertEquals(1, result.suspended());
        assertEquals(SubscriptionStatus.SUSPENDED, stale.getStatus());
        verify(events, times(2)).save(any(SubscriptionEvent.class));
    }

    @Test
    void aSecondRunWritesNoDuplicateEvents() {
        Subscription expired = subscription(SubscriptionStatus.TRIALING, NOW.minusDays(1), null);
        when(subscriptions.findByStatus(SubscriptionStatus.TRIALING))
                .thenReturn(List.of(expired));
        when(subscriptions.findByStatus(SubscriptionStatus.PAST_DUE))
                .thenReturn(List.of(expired));

        sweep.runOnce();
        SuspensionSweep.SweepResult second = sweep.runOnce();

        assertEquals(new SuspensionSweep.SweepResult(0, 0), second);
        verify(events, times(1)).save(any(SubscriptionEvent.class));
        verify(audit, times(1)).recordActor(any(), any(), any(), any(), any(), any(),
                any(), any(), any());
    }

    @Test
    void onlyTheDeadlineCheckedStatusesAreQueried() {
        when(subscriptions.findByStatus(SubscriptionStatus.TRIALING)).thenReturn(List.of());
        when(subscriptions.findByStatus(SubscriptionStatus.PAST_DUE)).thenReturn(List.of());

        sweep.runOnce();

        verify(subscriptions).findByStatus(SubscriptionStatus.TRIALING);
        verify(subscriptions).findByStatus(SubscriptionStatus.PAST_DUE);
        verifyNoMoreInteractions(subscriptions);
    }

    @Test
    void theDemoTenantIsNeverMovedOutOfItsTrial() {
        // M7-04: the demo org is a sales fixture - the sweep leaves it alone.
        Subscription expired = subscription(SubscriptionStatus.TRIALING, NOW.minusDays(1), null);
        when(subscriptions.findByStatus(SubscriptionStatus.TRIALING))
                .thenReturn(List.of(expired));
        when(subscriptions.findByStatus(SubscriptionStatus.PAST_DUE)).thenReturn(List.of());
        when(organisations.existsByIdAndIsDemoTrue(ORG)).thenReturn(true);

        SuspensionSweep.SweepResult result = sweep.runOnce();

        assertEquals(new SuspensionSweep.SweepResult(0, 0), result);
        assertEquals(SubscriptionStatus.TRIALING, expired.getStatus());
        verifyNoInteractions(events, audit);
    }

    @Test
    void thePropertyToggleDisablesTheScheduledRun() {
        SuspensionSweep disabled = new SuspensionSweep(subscriptions, events, organisations,
                audit, mock(PlatformTransactionManager.class), CLOCK, leases, false);

        disabled.scheduled();

        verifyNoInteractions(subscriptions, events, audit, leases);
    }

    @Test
    void anotherInstancesLeaseSkipsTheScheduledRun() {
        WorkerLeaseService heldElsewhere = mock(WorkerLeaseService.class);
        SuspensionSweep other = new SuspensionSweep(subscriptions, events, organisations,
                audit, mock(PlatformTransactionManager.class), CLOCK, heldElsewhere, true);

        other.scheduled();

        verifyNoInteractions(subscriptions, events, audit);
        verify(heldElsewhere, never()).release(anyString());
    }

    @Test
    void theScheduledRunExecutesWhenEnabled() {
        Subscription expired = subscription(SubscriptionStatus.TRIALING, NOW.minusDays(1), null);
        when(subscriptions.findByStatus(SubscriptionStatus.TRIALING))
                .thenReturn(List.of(expired));
        when(subscriptions.findByStatus(SubscriptionStatus.PAST_DUE))
                .thenReturn(List.of(expired));

        sweep.scheduled();

        verify(events).save(any(SubscriptionEvent.class));
        verify(leases).release(SuspensionSweep.WORKER_LEASE);
    }
}
