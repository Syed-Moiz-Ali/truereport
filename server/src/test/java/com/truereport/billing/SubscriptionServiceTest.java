package com.truereport.billing;

import com.truereport.tenancy.OrganisationCreatedEvent;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * M3-01: subscription service behaviour with mocked repositories - findForOrg
 * delegation, trial creation (Starter, 14 days, event) and idempotency.
 */
class SubscriptionServiceTest {

    private final UUID orgId = UUID.randomUUID();
    private final UUID planId = UUID.randomUUID();

    private SubscriptionRepository subscriptions;
    private PlanRepository plans;
    private SubscriptionEventRepository events;
    private SubscriptionService service;

    @BeforeEach
    void setUp() {
        subscriptions = mock(SubscriptionRepository.class);
        plans = mock(PlanRepository.class);
        events = mock(SubscriptionEventRepository.class);
        service = new SubscriptionService(subscriptions, plans, events);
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
        when(subscriptions.save(any(Subscription.class))).thenAnswer(inv -> inv.getArgument(0));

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
        when(subscriptions.save(any(Subscription.class))).thenAnswer(inv -> inv.getArgument(0));

        // The listener is what Spring invokes for the published event.
        service.onOrganisationCreated(new OrganisationCreatedEvent(orgId));

        verify(subscriptions).save(any(Subscription.class));
        verify(events).save(any(SubscriptionEvent.class));
    }
}
