package com.truereport.billing;

import com.truereport.billing.EntitlementService.JobCreateContext;
import com.truereport.billing.EntitlementService.JobCreateDecision;
import com.truereport.billing.EntitlementService.Meter;
import com.truereport.billing.EntitlementService.MeterStatus;
import com.truereport.billing.EntitlementService.Usage;
import com.truereport.shared.error.ApiException;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembershipRepository;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * M3-02: entitlement matrix - suspension (decision #9), hard job/seat meters
 * and the soft meters, with the ONLINE vs REPLAY split (§G.3, D-J4).
 */
class EntitlementServiceTest {

    private static final Instant NOW = Instant.parse("2026-12-17T09:30:00Z");

    private final UUID orgId = UUID.randomUUID();
    private final UUID subscriptionId = UUID.randomUUID();
    private final UUID planId = UUID.randomUUID();

    private SubscriptionRepository subscriptions;
    private PlanRepository plans;
    private SubscriptionEventRepository events;
    private UsageService usage;
    private OrganisationRepository organisations;
    private OrganisationMembershipRepository seats;
    private EntitlementService service;

    @BeforeEach
    void setUp() {
        subscriptions = mock(SubscriptionRepository.class);
        plans = mock(PlanRepository.class);
        events = mock(SubscriptionEventRepository.class);
        usage = mock(UsageService.class);
        organisations = mock(OrganisationRepository.class);
        seats = mock(OrganisationMembershipRepository.class);
        service = new EntitlementService(subscriptions, plans, events, usage, organisations,
                seats, Clock.fixed(NOW, ZoneOffset.UTC), true);
        when(organisations.findById(orgId))
                .thenReturn(Optional.of(new Organisation("Entitled Org", "entitled-org")));
        when(usage.currentPeriodStart()).thenReturn(LocalDate.of(2026, 12, 1));
    }

    private Subscription subscription(SubscriptionStatus status) {
        Subscription subscription = mock(Subscription.class);
        when(subscription.getId()).thenReturn(subscriptionId);
        when(subscription.getPlanId()).thenReturn(planId);
        when(subscription.getStatus()).thenReturn(status);
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.of(subscription));
        return subscription;
    }

    private Plan plan(int seatsIncluded, int jobsIncluded, int deliveries, long storage) {
        Plan plan = mock(Plan.class);
        when(plan.getCode()).thenReturn("STARTER");
        when(plan.getIncludedSeats()).thenReturn(seatsIncluded);
        when(plan.getIncludedJobsMonthly()).thenReturn(jobsIncluded);
        when(plan.getDeliveriesSoftMonthly()).thenReturn(deliveries);
        when(plan.getStorageSoftBytes()).thenReturn(storage);
        when(plans.findById(planId)).thenReturn(Optional.of(plan));
        return plan;
    }

    private static void assertCode(ApiException error, int status, String code) {
        assertEquals(status, error.status().value());
        assertEquals(code, error.code());
    }

    // ------------------------------------------------------------ suspension

    @Test
    void noSubscriptionAndActiveOrganisationIsNotSuspended() {
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());

        assertFalse(service.isSuspended(orgId));
        JobCreateDecision decision = service.checkJobCreate(orgId, JobCreateContext.ONLINE);
        assertFalse(decision.overLimit());
        assertDoesNotThrow(() -> service.checkPublish(orgId));
        assertDoesNotThrow(() -> service.checkSeatCreate(orgId));
    }

    @Test
    void disabledOrganisationIsSuspended() {
        Organisation disabled = new Organisation("Disabled Org", "disabled-org");
        disabled.setStatus("DISABLED");
        when(organisations.findById(orgId)).thenReturn(Optional.of(disabled));
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());

        assertTrue(service.isSuspended(orgId));
        assertCode(assertThrows(ApiException.class, () -> service.checkPublish(orgId)),
                403, "SUBSCRIPTION_SUSPENDED");
    }

    @Test
    void suspendedSubscriptionBlocksJobSeatAndPublish() {
        subscription(SubscriptionStatus.SUSPENDED);

        assertTrue(service.isSuspended(orgId));
        assertCode(assertThrows(ApiException.class,
                () -> service.checkJobCreate(orgId, JobCreateContext.ONLINE)),
                403, "SUBSCRIPTION_SUSPENDED");
        assertCode(assertThrows(ApiException.class,
                () -> service.checkJobCreate(orgId, JobCreateContext.REPLAY)),
                403, "SUBSCRIPTION_SUSPENDED");
        assertCode(assertThrows(ApiException.class, () -> service.checkSeatCreate(orgId)),
                403, "SUBSCRIPTION_SUSPENDED");
        assertCode(assertThrows(ApiException.class, () -> service.checkPublish(orgId)),
                403, "SUBSCRIPTION_SUSPENDED");
    }

    @Test
    void cancelledSubscriptionIsTerminalAndBlocks() {
        subscription(SubscriptionStatus.CANCELLED);

        assertTrue(service.isSuspended(orgId));
        assertCode(assertThrows(ApiException.class, () -> service.checkPublish(orgId)),
                403, "SUBSCRIPTION_SUSPENDED");
    }

    @Test
    void pastDueWithinGraceStillCreatesButPastGraceBlocks() {
        Subscription subscription = subscription(SubscriptionStatus.PAST_DUE);
        plan(5, 200, 500, 1024);
        when(subscription.isGraceExpired(any())).thenReturn(false);

        assertFalse(service.isSuspended(orgId));
        assertDoesNotThrow(() -> service.checkJobCreate(orgId, JobCreateContext.ONLINE));

        when(subscription.isGraceExpired(any())).thenReturn(true);
        assertTrue(service.isSuspended(orgId));
        assertCode(assertThrows(ApiException.class,
                () -> service.checkJobCreate(orgId, JobCreateContext.ONLINE)),
                403, "SUBSCRIPTION_SUSPENDED");
    }

    @Test
    void trialExpiryIsLeftToTheSchedulerAndDoesNotBlockHere() {
        subscription(SubscriptionStatus.TRIALING);
        plan(5, 200, 500, 1024);

        assertFalse(service.isSuspended(orgId));
        assertDoesNotThrow(() -> service.checkJobCreate(orgId, JobCreateContext.ONLINE));
    }

    // ---------------------------------------------------------------- meters

    @Test
    void onlineJobCreateOverTheLimitIsBlockedWithUsagePayload() {
        subscription(SubscriptionStatus.ACTIVE);
        plan(5, 2, 500, 1024);
        when(usage.jobsCreated(orgId)).thenReturn(2);

        ApiException error = assertThrows(ApiException.class,
                () -> service.checkJobCreate(orgId, JobCreateContext.ONLINE));

        assertCode(error, 402, "JOB_LIMIT_EXCEEDED");
        assertEquals(new Usage(2, 2, "STARTER"), error.properties().get("usage"));
        verify(events, never()).save(any());
    }

    @Test
    void replayOverTheLimitIsAcceptedAndFlaggedOncePerPeriod() {
        subscription(SubscriptionStatus.ACTIVE);
        plan(5, 2, 500, 1024);
        when(usage.jobsCreated(orgId)).thenReturn(2);
        when(events.existsBySubscriptionIdAndEventTypeAndOccurredAtAfter(
                eq(subscriptionId), eq(SubscriptionEvent.USAGE_OVER_LIMIT),
                eq(LocalDate.of(2026, 12, 1).atStartOfDay())))
                .thenReturn(false, true);

        JobCreateDecision first = service.checkJobCreate(orgId, JobCreateContext.REPLAY);
        assertTrue(first.overLimit());
        assertEquals(2, first.used());
        assertEquals(2, first.limit());
        verify(events, times(1)).save(any(SubscriptionEvent.class));

        JobCreateDecision second = service.checkJobCreate(orgId, JobCreateContext.REPLAY);
        assertTrue(second.overLimit());
        verify(events, times(1)).save(any(SubscriptionEvent.class));
    }

    @Test
    void seatLimitBlocksAtTheBoundaryAndAllowsOneBelow() {
        subscription(SubscriptionStatus.ACTIVE);
        plan(5, 200, 500, 1024);
        when(seats.countActiveSeatUsers(orgId)).thenReturn(4L);
        assertDoesNotThrow(() -> service.checkSeatCreate(orgId));

        when(seats.countActiveSeatUsers(orgId)).thenReturn(5L);
        ApiException error = assertThrows(ApiException.class, () -> service.checkSeatCreate(orgId));
        assertCode(error, 402, "SEAT_LIMIT_EXCEEDED");
        assertEquals(new Usage(5, 5, "STARTER"), error.properties().get("usage"));
    }

    @Test
    void softMetersNeverBlockAndFlagOnce() {
        subscription(SubscriptionStatus.ACTIVE);
        plan(5, 200, 10, 100);
        when(usage.deliveriesSent(orgId)).thenReturn(10);
        when(usage.storageBytes(orgId)).thenReturn(150L);
        when(events.existsBySubscriptionIdAndEventTypeAndOccurredAtAfter(any(), any(), any()))
                .thenReturn(false);

        MeterStatus deliveries = service.checkSoftMeter(orgId, Meter.DELIVERIES).orElseThrow();
        assertTrue(deliveries.overLimit());
        assertTrue(deliveries.warning());

        MeterStatus storage = service.checkSoftMeter(orgId, Meter.STORAGE).orElseThrow();
        assertTrue(storage.overLimit());
        verify(events, times(2)).save(any(SubscriptionEvent.class));
    }

    @Test
    void softMeterUnderTheLimitIsAQuietStatus() {
        subscription(SubscriptionStatus.ACTIVE);
        plan(5, 200, 10, 100);
        when(usage.deliveriesSent(orgId)).thenReturn(3);

        MeterStatus status = service.checkSoftMeter(orgId, Meter.DELIVERIES).orElseThrow();
        assertFalse(status.overLimit());
        assertFalse(status.warning());
        verify(events, never()).save(any());
    }

    @Test
    void missingSubscriptionMeansNoMeterDataForSoftChecks() {
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());

        assertTrue(service.checkSoftMeter(orgId, Meter.STORAGE).isEmpty());
    }

    // ------------------------------------------------------------ M5-05 SMS gate

    @Test
    void smsGateRequiresThePlanFeatureThenTheMonthlyCap() {
        subscription(SubscriptionStatus.ACTIVE);
        Plan plan = plan(5, 200, 10, 1024);
        when(plan.isSmsEnabled()).thenReturn(false);
        assertEquals(EntitlementService.SMS_BLOCK_FEATURE, service.smsBlockReason(orgId));

        when(plan.isSmsEnabled()).thenReturn(true);
        when(usage.deliveriesSent(orgId)).thenReturn(9);
        assertNull(service.smsBlockReason(orgId));

        when(usage.deliveriesSent(orgId)).thenReturn(10);
        assertEquals(EntitlementService.SMS_BLOCK_CAP, service.smsBlockReason(orgId),
                "the 2,501st Growth SMS is blocked at the cap boundary");
    }

    @Test
    void smsGateFailsOpenWithoutBillingDataAndIsDisabledByTheKillSwitch() {
        assertNull(service.smsBlockReason(null));
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());
        assertNull(service.smsBlockReason(orgId), "missing billing data never blocks");

        subscription(SubscriptionStatus.ACTIVE);
        Plan plan = plan(5, 200, 10, 1024);
        when(plan.isSmsEnabled()).thenReturn(false);
        EntitlementService disabled = new EntitlementService(subscriptions, plans, events, usage,
                organisations, seats, Clock.fixed(NOW, ZoneOffset.UTC), false);
        assertNull(disabled.smsBlockReason(orgId), "the operator kill switch disables the gate");
    }

    // ------------------------------------------------------- M5-06 WhatsApp gate

    @Test
    void whatsappGateRequiresThePlanFeatureThenTheMonthlyCap() {
        subscription(SubscriptionStatus.ACTIVE);
        Plan plan = plan(5, 200, 10, 1024);
        when(plan.isWhatsappEnabled()).thenReturn(false);
        assertEquals(EntitlementService.WHATSAPP_BLOCK_FEATURE,
                service.whatsappBlockReason(orgId));

        when(plan.isWhatsappEnabled()).thenReturn(true);
        when(usage.deliveriesSent(orgId)).thenReturn(9);
        assertNull(service.whatsappBlockReason(orgId));

        when(usage.deliveriesSent(orgId)).thenReturn(10);
        assertEquals(EntitlementService.WHATSAPP_BLOCK_CAP,
                service.whatsappBlockReason(orgId),
                "the cap boundary blocks the next WhatsApp send");
    }

    @Test
    void whatsappGateFailsOpenWithoutBillingDataAndIsDisabledByTheKillSwitch() {
        assertNull(service.whatsappBlockReason(null));
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());
        assertNull(service.whatsappBlockReason(orgId), "missing billing data never blocks");

        subscription(SubscriptionStatus.ACTIVE);
        Plan plan = plan(5, 200, 10, 1024);
        when(plan.isWhatsappEnabled()).thenReturn(false);
        EntitlementService disabled = new EntitlementService(subscriptions, plans, events, usage,
                organisations, seats, Clock.fixed(NOW, ZoneOffset.UTC), false);
        assertNull(disabled.whatsappBlockReason(orgId),
                "the operator kill switch disables the gate");
    }

    // -------------------------------------------------------- M5-07 push gate

    @Test
    void pushGateRequiresOnlyThePlanFeature() {
        subscription(SubscriptionStatus.ACTIVE);
        Plan plan = plan(5, 200, 10, 1024);
        when(plan.isPushEnabled()).thenReturn(false);
        assertEquals(EntitlementService.PUSH_BLOCK_FEATURE, service.pushBlockReason(orgId));

        when(plan.isPushEnabled()).thenReturn(true);
        // Push is not a report delivery: the deliveries cap never applies.
        when(usage.deliveriesSent(orgId)).thenReturn(Integer.MAX_VALUE);
        assertNull(service.pushBlockReason(orgId));
    }

    @Test
    void pushGateFailsOpenWithoutBillingDataAndIsDisabledByTheKillSwitch() {
        assertNull(service.pushBlockReason(null));
        when(subscriptions.findByOrganisationId(orgId)).thenReturn(Optional.empty());
        assertNull(service.pushBlockReason(orgId), "missing billing data never blocks");

        subscription(SubscriptionStatus.ACTIVE);
        Plan plan = plan(5, 200, 10, 1024);
        when(plan.isPushEnabled()).thenReturn(false);
        EntitlementService disabled = new EntitlementService(subscriptions, plans, events, usage,
                organisations, seats, Clock.fixed(NOW, ZoneOffset.UTC), false);
        assertNull(disabled.pushBlockReason(orgId),
                "the operator kill switch disables the gate");
    }

    @Test
    void theOperatorKillSwitchDisablesHardEnforcement() {
        EntitlementService disabled = new EntitlementService(subscriptions, plans, events, usage,
                organisations, seats, Clock.fixed(NOW, ZoneOffset.UTC), false);
        when(subscriptions.findByOrganisationId(orgId))
                .thenReturn(Optional.of(mock(Subscription.class)));

        assertFalse(disabled.checkJobCreate(orgId, JobCreateContext.ONLINE).overLimit());
        assertDoesNotThrow(() -> disabled.checkSeatCreate(orgId));
        assertDoesNotThrow(() -> disabled.checkPublish(orgId));
    }
}
