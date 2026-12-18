package com.truereport.billing;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.leases.WorkerLeaseService;
import com.truereport.shared.mail.MailService;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.transaction.PlatformTransactionManager;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static org.mockito.Mockito.when;

/**
 * M3-05: dunning + rollover state machine with a fixed clock and mocked
 * collaborators - a period rolls exactly once and mints one invoice, the
 * meter key is seeded (never zeroed), each offset reminds exactly once, a
 * paid/void invoice is silent, dunning never suspends (the M3-04 sweep owns
 * that), and the property toggles disable the scheduled ticks.
 */
class DunningSchedulerTest {

    private static final LocalDateTime NOW = LocalDateTime.of(2026, 12, 17, 12, 0);
    private static final Clock CLOCK =
            Clock.fixed(NOW.toInstant(ZoneOffset.UTC), ZoneOffset.UTC);
    private static final UUID ORG = UUID.randomUUID();
    private static final UUID PLAN = UUID.randomUUID();
    private static final String BILLING_EMAIL = "billing@m305.test";

    private SubscriptionRepository subscriptions;
    private InvoiceRepository invoices;
    private SubscriptionEventRepository events;
    private UsageCounterRepository counters;
    private OrganisationRepository organisations;
    private InvoiceService invoiceService;
    private MailService mail;
    private FieldAuditService audit;
    private WorkerLeaseService leases;
    private DunningScheduler scheduler;

    /** Stands in for the append-only table so re-runs see the first run's rows. */
    private final List<SubscriptionEvent> storedEvents = new ArrayList<>();

    @BeforeEach
    void setUp() {
        subscriptions = mock(SubscriptionRepository.class);
        invoices = mock(InvoiceRepository.class);
        events = mock(SubscriptionEventRepository.class);
        counters = mock(UsageCounterRepository.class);
        organisations = mock(OrganisationRepository.class);
        invoiceService = mock(InvoiceService.class);
        mail = mock(MailService.class);
        audit = mock(FieldAuditService.class);
        leases = mock(WorkerLeaseService.class);
        storedEvents.clear();
        when(events.save(any(SubscriptionEvent.class))).thenAnswer(invocation -> {
            SubscriptionEvent event = invocation.getArgument(0);
            storedEvents.add(event);
            return event;
        });
        when(events.findBySubscriptionIdAndEventType(any(), any())).thenAnswer(invocation ->
                storedEvents.stream()
                        .filter(event -> event.getSubscriptionId()
                                .equals(invocation.getArgument(0)))
                        .filter(event -> event.getEventType().equals(invocation.getArgument(1)))
                        .toList());
        scheduler = new DunningScheduler(subscriptions, invoices, events, counters,
                organisations, invoiceService, mail, audit,
                mock(PlatformTransactionManager.class), CLOCK, leases, true, true, "1,7,13");
    }

    private static Subscription subscription(SubscriptionStatus status,
                                             LocalDateTime periodStart,
                                             LocalDateTime periodEnd,
                                             LocalDateTime graceEnd) {
        Subscription subscription = new Subscription(ORG, PLAN, status, periodStart,
                periodEnd, null, graceEnd);
        subscription.ensureId();
        return subscription;
    }

    private static Invoice issuedInvoice(UUID subscriptionId, LocalDateTime dueAt) {
        Invoice invoice = new Invoice(ORG, subscriptionId, "M305 Org", "TrueReport",
                dueAt.toLocalDate().minusDays(30), dueAt.toLocalDate(), 14900, 500, 745, 15645,
                null, null, null, null);
        invoice.ensureId();
        invoice.issue("INV-2026-000123", dueAt.minusDays(30), dueAt);
        return invoice;
    }

    private static Organisation organisationWithEmail(String email) {
        Organisation organisation = mock(Organisation.class);
        when(organisation.getBillingEmail()).thenReturn(email);
        return organisation;
    }

    private List<String> eventTypes() {
        return storedEvents.stream().map(SubscriptionEvent::getEventType).toList();
    }

    // ------------------------------------------------------------------
    // Rollover
    // ------------------------------------------------------------------

    @Test
    void anEndedActivePeriodAdvancesAndMintsOneInvoice() {
        Subscription ended = subscription(SubscriptionStatus.ACTIVE,
                NOW.minusMonths(1), NOW.minusMinutes(1), null);
        when(subscriptions.findByStatusAndCurrentPeriodEndLessThanEqual(
                eq(SubscriptionStatus.ACTIVE), eq(NOW))).thenReturn(List.of(ended));
        when(subscriptions.findById(ended.getId())).thenReturn(Optional.of(ended));
        when(invoices.existsByOrganisationIdAndPeriodStartAndPeriodEnd(any(), any(), any()))
                .thenReturn(false);

        DunningScheduler.RolloverResult result = scheduler.runRolloverOnce();

        assertEquals(new DunningScheduler.RolloverResult(1, 1), result);
        assertEquals(NOW.minusMinutes(1), ended.getCurrentPeriodStart());
        assertEquals(NOW.minusMinutes(1).plusMonths(1), ended.getCurrentPeriodEnd());
        LocalDate start = NOW.minusMinutes(1).toLocalDate();
        LocalDate end = NOW.minusMinutes(1).plusMonths(1).minusDays(1).toLocalDate();
        verify(invoiceService).generateForPeriod(ORG, start, end);
        // M3-02 period keys are UTC month starts; INSERT IGNORE seeds, never zeroes.
        verify(counters).insertIfAbsent(ORG, YearMonth.from(NOW.minusMinutes(1)).atDay(1), NOW);
        verifyNoMoreInteractions(counters);
        assertEquals(List.of(SubscriptionEvent.PERIOD_ROLLED_OVER), eventTypes());
        verify(audit).recordActor(isNull(), eq("SYSTEM"),
                eq("SUBSCRIPTION_PERIOD_ROLLED_OVER"), eq("SUBSCRIPTION"), eq(ended.getId()),
                any(), eq("period ended"), eq(ORG), isNull());
    }

    @Test
    void aSecondRolloverRunDoesNothingBecauseTheNewPeriodIsInTheFuture() {
        Subscription ended = subscription(SubscriptionStatus.ACTIVE,
                NOW.minusMonths(1), NOW.minusMinutes(1), null);
        when(subscriptions.findByStatusAndCurrentPeriodEndLessThanEqual(
                eq(SubscriptionStatus.ACTIVE), eq(NOW))).thenReturn(List.of(ended));
        when(subscriptions.findById(ended.getId())).thenReturn(Optional.of(ended));

        scheduler.runRolloverOnce();
        DunningScheduler.RolloverResult second = scheduler.runRolloverOnce();

        assertEquals(new DunningScheduler.RolloverResult(0, 0), second);
        verify(invoiceService, times(1)).generateForPeriod(any(), any(), any());
        assertEquals(List.of(SubscriptionEvent.PERIOD_ROLLED_OVER), eventTypes());
    }

    @Test
    void anExistingInvoiceForThePeriodIsNotMintedTwice() {
        Subscription ended = subscription(SubscriptionStatus.ACTIVE,
                NOW.minusMonths(1), NOW.minusMinutes(1), null);
        when(subscriptions.findByStatusAndCurrentPeriodEndLessThanEqual(
                eq(SubscriptionStatus.ACTIVE), eq(NOW))).thenReturn(List.of(ended));
        when(subscriptions.findById(ended.getId())).thenReturn(Optional.of(ended));
        when(invoices.existsByOrganisationIdAndPeriodStartAndPeriodEnd(any(), any(), any()))
                .thenReturn(true);

        DunningScheduler.RolloverResult result = scheduler.runRolloverOnce();

        assertEquals(new DunningScheduler.RolloverResult(1, 0), result);
        verify(invoiceService, never()).generateForPeriod(any(), any(), any());
        assertEquals(NOW.minusMinutes(1).plusMonths(1), ended.getCurrentPeriodEnd());
    }

    @Test
    void aSubscriptionThatChangedStatusAfterTheQueryIsSkipped() {
        Subscription noLongerActive = subscription(SubscriptionStatus.PAST_DUE,
                NOW.minusMonths(1), NOW.minusMinutes(1), NOW.plusDays(5));
        when(subscriptions.findByStatusAndCurrentPeriodEndLessThanEqual(
                eq(SubscriptionStatus.ACTIVE), eq(NOW))).thenReturn(List.of(noLongerActive));
        when(subscriptions.findById(noLongerActive.getId()))
                .thenReturn(Optional.of(noLongerActive));

        DunningScheduler.RolloverResult result = scheduler.runRolloverOnce();

        assertEquals(new DunningScheduler.RolloverResult(0, 0), result);
        verify(subscriptions, never()).save(any());
        verifyNoInteractions(invoiceService, counters);
    }

    // ------------------------------------------------------------------
    // Dunning
    // ------------------------------------------------------------------

    @Test
    void aPastDueInvoiceMovesToPastDueAndRemindsEachOffsetOnce() {
        Subscription active = subscription(SubscriptionStatus.ACTIVE,
                NOW.minusMonths(1), NOW.plusDays(10), null);
        Invoice invoice = issuedInvoice(active.getId(), NOW.minusDays(8));
        when(invoices.findByStatus(InvoiceStatus.ISSUED)).thenReturn(List.of(invoice));
        when(invoices.findById(invoice.getId())).thenReturn(Optional.of(invoice));
        when(subscriptions.findById(active.getId())).thenReturn(Optional.of(active));
        Organisation organisation = organisationWithEmail(BILLING_EMAIL);
        when(organisations.findById(ORG)).thenReturn(Optional.of(organisation));
        when(mail.send(any(), any(), any())).thenReturn(true);

        DunningScheduler.DunningResult result = scheduler.runDunningOnce();

        // Day 8: offsets 1 and 7 are due, 13 is not.
        assertEquals(new DunningScheduler.DunningResult(1, 2), result);
        assertEquals(SubscriptionStatus.PAST_DUE, active.getStatus());
        assertEquals(invoice.getDueAt().plusDays(SubscriptionLifecycle.GRACE_DAYS),
                active.getGraceEndsAt());
        verify(mail, times(2)).send(eq(BILLING_EMAIL), any(), any());
        assertEquals(List.of(SubscriptionEvent.PAST_DUE, SubscriptionEvent.DUNNING_REMINDER,
                SubscriptionEvent.DUNNING_REMINDER), eventTypes());

        DunningScheduler.DunningResult second = scheduler.runDunningOnce();

        assertEquals(new DunningScheduler.DunningResult(0, 0), second);
        verify(mail, times(2)).send(any(), any(), any());
        assertEquals(3, storedEvents.size());
    }

    @Test
    void aPaidOrVoidInvoiceIsNeverDunnedEvenIfItWonTheQueryRace() {
        Subscription active = subscription(SubscriptionStatus.ACTIVE,
                NOW.minusMonths(1), NOW.plusDays(10), null);
        Invoice paid = issuedInvoice(active.getId(), NOW.minusDays(8));
        paid.markPaid(NOW.minusDays(1));
        when(invoices.findByStatus(InvoiceStatus.ISSUED)).thenReturn(List.of(paid));
        when(invoices.findById(paid.getId())).thenReturn(Optional.of(paid));

        DunningScheduler.DunningResult result = scheduler.runDunningOnce();

        assertEquals(new DunningScheduler.DunningResult(0, 0), result);
        assertEquals(SubscriptionStatus.ACTIVE, active.getStatus());
        verifyNoInteractions(mail);
        verify(events, never()).save(any());
    }

    @Test
    void anInvoiceNotYetDueSendsNothing() {
        Invoice invoice = issuedInvoice(UUID.randomUUID(), NOW.plusDays(1));
        when(invoices.findByStatus(InvoiceStatus.ISSUED)).thenReturn(List.of(invoice));
        when(invoices.findById(invoice.getId())).thenReturn(Optional.of(invoice));

        DunningScheduler.DunningResult result = scheduler.runDunningOnce();

        assertEquals(new DunningScheduler.DunningResult(0, 0), result);
        verifyNoInteractions(mail);
    }

    @Test
    void dunningNeverSuspendsTheSubscription() {
        // Grace already exhausted: the M3-04 sweep owns suspension, not this tick.
        Subscription inGrace = subscription(SubscriptionStatus.PAST_DUE,
                NOW.minusMonths(2), NOW.minusDays(30), NOW.minusDays(1));
        Invoice invoice = issuedInvoice(inGrace.getId(), NOW.minusDays(20));
        when(invoices.findByStatus(InvoiceStatus.ISSUED)).thenReturn(List.of(invoice));
        when(invoices.findById(invoice.getId())).thenReturn(Optional.of(invoice));
        when(subscriptions.findById(inGrace.getId())).thenReturn(Optional.of(inGrace));
        Organisation organisation = organisationWithEmail(BILLING_EMAIL);
        when(organisations.findById(ORG)).thenReturn(Optional.of(organisation));
        when(mail.send(any(), any(), any())).thenReturn(true);

        DunningScheduler.DunningResult result = scheduler.runDunningOnce();

        assertEquals(0, result.movedToPastDue());
        assertEquals(SubscriptionStatus.PAST_DUE, inGrace.getStatus());
        verify(subscriptions, never()).save(any());
    }

    @Test
    void aFailedMailSendRecordsNothingSoTheNextTickRetries() {
        Subscription active = subscription(SubscriptionStatus.ACTIVE,
                NOW.minusMonths(1), NOW.plusDays(10), null);
        Invoice invoice = issuedInvoice(active.getId(), NOW.minusDays(2));
        when(invoices.findByStatus(InvoiceStatus.ISSUED)).thenReturn(List.of(invoice));
        when(invoices.findById(invoice.getId())).thenReturn(Optional.of(invoice));
        when(subscriptions.findById(active.getId())).thenReturn(Optional.of(active));
        Organisation organisation = organisationWithEmail(BILLING_EMAIL);
        when(organisations.findById(ORG)).thenReturn(Optional.of(organisation));
        when(mail.send(any(), any(), any())).thenReturn(false);

        DunningScheduler.DunningResult result = scheduler.runDunningOnce();

        assertEquals(0, result.remindersSent());
        assertEquals(List.of(SubscriptionEvent.PAST_DUE), eventTypes());

        when(mail.send(any(), any(), any())).thenReturn(true);
        DunningScheduler.DunningResult retried = scheduler.runDunningOnce();

        assertEquals(1, retried.remindersSent());
    }

    @Test
    void noReminderWithoutARecipient() {
        Subscription active = subscription(SubscriptionStatus.ACTIVE,
                NOW.minusMonths(1), NOW.plusDays(10), null);
        Invoice invoice = issuedInvoice(active.getId(), NOW.minusDays(2));
        when(invoices.findByStatus(InvoiceStatus.ISSUED)).thenReturn(List.of(invoice));
        when(invoices.findById(invoice.getId())).thenReturn(Optional.of(invoice));
        when(subscriptions.findById(active.getId())).thenReturn(Optional.of(active));
        Organisation silent = mock(Organisation.class);
        when(organisations.findById(ORG)).thenReturn(Optional.of(silent));

        DunningScheduler.DunningResult result = scheduler.runDunningOnce();

        assertEquals(0, result.remindersSent());
        verifyNoInteractions(mail);
    }

    @Test
    void aConfiguredOffsetControlsWhenTheReminderGoesOut() {
        DunningScheduler onlyDayThree = new DunningScheduler(subscriptions, invoices, events,
                counters, organisations, invoiceService, mail, audit,
                mock(PlatformTransactionManager.class), CLOCK, leases, true, true, "3");
        Subscription active = subscription(SubscriptionStatus.ACTIVE,
                NOW.minusMonths(1), NOW.plusDays(10), null);
        Invoice invoice = issuedInvoice(active.getId(), NOW.minusDays(4));
        when(invoices.findByStatus(InvoiceStatus.ISSUED)).thenReturn(List.of(invoice));
        when(invoices.findById(invoice.getId())).thenReturn(Optional.of(invoice));
        when(subscriptions.findById(active.getId())).thenReturn(Optional.of(active));
        Organisation organisation = organisationWithEmail(BILLING_EMAIL);
        when(organisations.findById(ORG)).thenReturn(Optional.of(organisation));
        when(mail.send(any(), any(), any())).thenReturn(true);

        assertEquals(1, onlyDayThree.runDunningOnce().remindersSent());
        assertEquals(1, storedEvents.stream()
                .filter(event -> SubscriptionEvent.DUNNING_REMINDER
                        .equals(event.getEventType()))
                .filter(event -> event.getPayloadJson().contains("\"offsetDays\":3"))
                .count());
    }

    @Test
    void offsetsAreParsedSortedDeduplicatedAndDefensive() {
        assertEquals(List.of(1, 7, 13), DunningScheduler.parseOffsets("13, 1, 7, 7, junk, -2"));
        assertEquals(List.of(0, 3), DunningScheduler.parseOffsets("3,0"));
        assertEquals(List.of(), DunningScheduler.parseOffsets(""));
        assertEquals(List.of(), DunningScheduler.parseOffsets(null));
    }

    // ------------------------------------------------------------------
    // Toggles
    // ------------------------------------------------------------------

    @Test
    void thePropertyTogglesDisableBothScheduledRuns() {
        DunningScheduler disabled = new DunningScheduler(subscriptions, invoices, events,
                counters, organisations, invoiceService, mail, audit,
                mock(PlatformTransactionManager.class), CLOCK, leases, false, false, "1,7,13");

        disabled.scheduledRollover();
        disabled.scheduledDunning();

        verifyNoInteractions(subscriptions, invoices, mail);
    }
}
