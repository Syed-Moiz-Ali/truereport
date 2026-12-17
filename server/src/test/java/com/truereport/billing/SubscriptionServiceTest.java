package com.truereport.billing;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.outbox.OutboxWriter;
import com.truereport.tenancy.OrganisationCreatedEvent;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.time.Clock;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * M3-01/M3-04: subscription service behaviour with mocked repositories -
 * findForOrg delegation, trial creation (Starter, 14 days, event),
 * idempotency and payment-driven reactivation (decision #9).
 */
class SubscriptionServiceTest {

    private static final LocalDateTime NOW = LocalDateTime.of(2026, 12, 17, 12, 0);
    private static final Clock CLOCK =
            Clock.fixed(NOW.toInstant(ZoneOffset.UTC), ZoneOffset.UTC);

    private final UUID orgId = UUID.randomUUID();
    private final UUID planId = UUID.randomUUID();
    private final UUID subscriptionId = UUID.randomUUID();
    private final UUID actorId = UUID.randomUUID();

    private SubscriptionRepository subscriptions;
    private PlanRepository plans;
    private SubscriptionEventRepository events;
    private InvoiceRepository invoices;
    private FieldAuditService audit;
    private OutboxWriter outbox;
    private SubscriptionService service;

    @BeforeEach
    void setUp() {
        subscriptions = mock(SubscriptionRepository.class);
        plans = mock(PlanRepository.class);
        events = mock(SubscriptionEventRepository.class);
        invoices = mock(InvoiceRepository.class);
        audit = mock(FieldAuditService.class);
        outbox = mock(OutboxWriter.class);
        service = new SubscriptionService(subscriptions, plans, events, invoices, audit, CLOCK,
                outbox);
    }

    private Plan starter() {
        Plan starter = mock(Plan.class);
        when(starter.getId()).thenReturn(planId);
        when(starter.getCode()).thenReturn(Plan.STARTER_CODE);
        when(plans.findByCode(Plan.STARTER_CODE)).thenReturn(Optional.of(starter));
        return starter;
    }

    @Test
    void findForOrgReturnsTheSubscriptionOrEmpty() {
        Subscription subscription = mock(Subscription.class);
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.of(subscription));
        assertEquals(Optional.of(subscription), service.findForOrg(orgId));

        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());
        assertTrue(service.findForOrg(orgId).isEmpty());
    }

    @Test
    void startTrialCreatesTrialingStarterWithEvent() {
        starter();
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());
        when(subscriptions.save(any(Subscription.class))).thenAnswer(inv -> {
            Subscription subscription = inv.getArgument(0);
            subscription.ensureId();
            return subscription;
        });

        Subscription created = service.startTrial(orgId);

        assertEquals(orgId, created.getOrganisationId());
        assertEquals(planId, created.getPlanId());
        assertEquals(SubscriptionStatus.TRIALING, created.getStatus());
        assertEquals("MANUAL", created.getProvider());
        assertEquals(null, created.getGatewayRef());
        assertEquals(null, created.getGraceEndsAt());
        assertNotNull(created.getTrialEndsAt());
        assertEquals(created.getCurrentPeriodEnd(), created.getTrialEndsAt(),
                "the trial is the first period");
        assertEquals(SubscriptionLifecycle.trialEnd(created.getCurrentPeriodStart()),
                created.getTrialEndsAt());

        ArgumentCaptor<SubscriptionEvent> event = ArgumentCaptor.forClass(SubscriptionEvent.class);
        verify(events).save(event.capture());
        assertEquals(SubscriptionEvent.SUBSCRIPTION_STARTED, event.getValue().getEventType());
        assertTrue(event.getValue().getPayloadJson().contains("\"planCode\":\"STARTER\""));
        assertEquals(created.getId(), event.getValue().getSubscriptionId());
    }

    @Test
    void startTrialIsIdempotentWhenSubscriptionExists() {
        Subscription existing = mock(Subscription.class);
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.of(existing));

        assertEquals(existing, service.startTrial(orgId));

        verify(subscriptions, never()).save(any());
        verifyNoInteractions(plans, events);
    }

    @Test
    void startTrialFailsLoudlyWithoutTheSeededStarterPlan() {
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());
        when(plans.findByCode(Plan.STARTER_CODE)).thenReturn(Optional.empty());

        IllegalStateException failure =
                assertThrows(IllegalStateException.class, () -> service.startTrial(orgId));
        assertTrue(failure.getMessage().contains("V174"));
        verify(subscriptions, never()).save(any());
        verifyNoInteractions(events);
    }

    @Test
    void organisationCreatedEventStartsTheTrial() {
        starter();
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());
        when(subscriptions.save(any(Subscription.class))).thenAnswer(inv -> {
            Subscription subscription = inv.getArgument(0);
            subscription.ensureId();
            return subscription;
        });

        // The listener is what Spring invokes for the published event.
        service.onOrganisationCreated(new OrganisationCreatedEvent(orgId));

        verify(subscriptions).save(any(Subscription.class));
        verify(events).save(any(SubscriptionEvent.class));
    }

    // ------------------------------------------------------------------
    // M3-04: payment-driven reactivation (decision #9)
    // ------------------------------------------------------------------

    private Subscription subscription(SubscriptionStatus status) {
        return new Subscription(orgId, planId, status, NOW.minusDays(30), NOW,
                NOW.minusDays(16), NOW.minusDays(2));
    }

    @Test
    void reactivationResumesASuspendedSubscriptionOnceTheBalanceIsSettled() {
        Subscription suspended = subscription(SubscriptionStatus.SUSPENDED);
        when(subscriptions.findById(subscriptionId)).thenReturn(Optional.of(suspended));
        when(invoices.existsBySubscriptionIdAndStatus(subscriptionId, InvoiceStatus.ISSUED))
                .thenReturn(false);

        assertTrue(service.reactivateIfSettled(subscriptionId, actorId, "PLATFORM_BILLING"));

        assertEquals(SubscriptionStatus.ACTIVE, suspended.getStatus());
        assertNull(suspended.getGraceEndsAt());
        ArgumentCaptor<SubscriptionEvent> event = ArgumentCaptor.forClass(SubscriptionEvent.class);
        verify(events).save(event.capture());
        assertEquals(SubscriptionEvent.REACTIVATED, event.getValue().getEventType());
        assertEquals(subscriptionId, event.getValue().getSubscriptionId());
        assertTrue(event.getValue().getPayloadJson().contains("\"from\":\"SUSPENDED\""));
        verify(audit).recordActor(eq(actorId), eq("PLATFORM_BILLING"),
                eq("SUBSCRIPTION_REACTIVATED"), eq("SUBSCRIPTION"), eq(subscriptionId), any(),
                eq("payment settled"), eq(orgId), any());
    }

    @Test
    void reactivationAlsoResumesAGracePeriod() {
        Subscription inGrace = subscription(SubscriptionStatus.PAST_DUE);
        when(subscriptions.findById(subscriptionId)).thenReturn(Optional.of(inGrace));
        when(invoices.existsBySubscriptionIdAndStatus(subscriptionId, InvoiceStatus.ISSUED))
                .thenReturn(false);

        assertTrue(service.reactivateIfSettled(subscriptionId, actorId, "PLATFORM_BILLING"));
        assertEquals(SubscriptionStatus.ACTIVE, inGrace.getStatus());
    }

    @Test
    void anOutstandingIssuedInvoiceKeepsGraceOrSuspension() {
        Subscription suspended = subscription(SubscriptionStatus.SUSPENDED);
        when(subscriptions.findById(subscriptionId)).thenReturn(Optional.of(suspended));
        when(invoices.existsBySubscriptionIdAndStatus(subscriptionId, InvoiceStatus.ISSUED))
                .thenReturn(true);

        assertFalse(service.reactivateIfSettled(subscriptionId, actorId, "PLATFORM_BILLING"));

        assertEquals(SubscriptionStatus.SUSPENDED, suspended.getStatus());
        verify(subscriptions, never()).save(any());
        verify(events, never()).save(any());
    }

    @Test
    void onlyPastDueOrSuspendedSubscriptionsReactivate() {
        for (SubscriptionStatus status : List.of(SubscriptionStatus.ACTIVE,
                SubscriptionStatus.TRIALING, SubscriptionStatus.CANCELLED)) {
            Subscription subscription = subscription(status);
            when(subscriptions.findById(subscriptionId)).thenReturn(Optional.of(subscription));
            assertFalse(service.reactivateIfSettled(subscriptionId, actorId, "PLATFORM_BILLING"));
            assertEquals(status, subscription.getStatus());
        }
        verifyNoInteractions(invoices);
        verify(events, never()).save(any());
    }

    @Test
    void anUnknownSubscriptionDoesNothing() {
        when(subscriptions.findById(subscriptionId)).thenReturn(Optional.empty());

        assertFalse(service.reactivateIfSettled(subscriptionId, actorId, "PLATFORM_BILLING"));

        verifyNoInteractions(invoices, events);
    }
}
