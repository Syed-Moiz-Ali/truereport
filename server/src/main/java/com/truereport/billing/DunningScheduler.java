package com.truereport.billing;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.leases.WorkerLeaseService;
import com.truereport.shared.mail.MailService;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * M3-05: dunning + subscription period rollover (spec M3-billing §C/§G.5/§H,
 * decision #9, card M3-05 "Email only (no push)").
 *
 * <p><b>Rollover</b> (§H): an ACTIVE subscription whose {@code current_period_end}
 * has passed advances one monthly period ({@code start = old end,
 * end = old end + 1 month}), mints the next-period DRAFT through
 * {@link InvoiceService#generateForPeriod}, seeds the new meter period key
 * (M3-02 keys are UTC month starts; {@code INSERT IGNORE} never zeroes a month
 * still in use) and appends a {@code PERIOD_ROLLED_OVER} event + audit row.
 * Idempotent: the advanced period is in the future, so a re-run selects nothing;
 * the optimistic {@code @Version} arbitrates a multi-instance race and the
 * per-period invoice existence check stops duplicates (V175 has no unique
 * index on organisation+period). One period per tick: a long outage catches up
 * one period per pass instead of minting months of invoices at once.
 *
 * <p><b>Dunning</b> (§G.5): an ISSUED invoice past its due date first moves an
 * ACTIVE subscription to PAST_DUE with grace ending 14 days after the due date
 * (the M3-04 sweep then suspends at grace end - the handoff the sweep's javadoc
 * reserves for this card). Reminder emails then go out at the configured
 * offsets (default day 1/7/13), each exactly once per invoice: the
 * {@code DUNNING_REMINDER} event payload carries invoice id + offset and is the
 * guard, so a re-run sends nothing. PAID/VOID invoices are never selected and a
 * payment removes the row from the ISSUED set, so no mail follows settlement.
 * A failed mail send records no event, so the next tick retries.
 *
 * <p>Email only - no push notifications (decision #3, card note). Recipients are
 * the organisation billing email with the contact email as fallback; fan-out to
 * org owners has no query in this repo yet and is a documented follow-up.
 * Each tick runs under its own M6-05 worker lease ({@value #ROLLOVER_LEASE},
 * {@value #DUNNING_LEASE}), so a second instance skips instead of repeating.
 * Toggles: {@code truereport.billing.rollover.enabled},
 * {@code truereport.billing.dunning.enabled} (both default true);
 * cadence {@code ...fixed-delay-ms} (default 1h, the tick is idempotent);
 * offsets {@code truereport.billing.dunning.offsets-days} (default 1,7,13).
 */
@Service
public class DunningScheduler {

    private static final Logger LOG = LoggerFactory.getLogger(DunningScheduler.class);

    /** Audit actor for scheduler-driven rows: no human triggered them. */
    static final String SYSTEM_ACTOR = SuspensionSweep.SYSTEM_ACTOR;

    /** M6-05 lease units: rollover and dunning tick independently. */
    static final String ROLLOVER_LEASE = "rollover";
    static final String DUNNING_LEASE = "dunning";

    public record RolloverResult(int rolledOver, int invoicesGenerated) {
    }

    public record DunningResult(int movedToPastDue, int remindersSent) {
    }

    private final SubscriptionRepository subscriptions;
    private final InvoiceRepository invoices;
    private final SubscriptionEventRepository events;
    private final UsageCounterRepository counters;
    private final OrganisationRepository organisations;
    private final InvoiceService invoiceService;
    private final MailService mail;
    private final FieldAuditService audit;
    private final TransactionTemplate transaction;
    private final Clock clock;
    private final WorkerLeaseService leases;
    private final boolean rolloverEnabled;
    private final boolean dunningEnabled;
    private final List<Integer> offsetsDays;

    public DunningScheduler(SubscriptionRepository subscriptions, InvoiceRepository invoices,
                            SubscriptionEventRepository events, UsageCounterRepository counters,
                            OrganisationRepository organisations, InvoiceService invoiceService,
                            MailService mail, FieldAuditService audit,
                            PlatformTransactionManager transactionManager, Clock clock,
                            WorkerLeaseService leases,
                            @Value("${truereport.billing.rollover.enabled:true}")
                            boolean rolloverEnabled,
                            @Value("${truereport.billing.dunning.enabled:true}")
                            boolean dunningEnabled,
                            @Value("${truereport.billing.dunning.offsets-days:1,7,13}")
                            String offsetsDays) {
        this.subscriptions = subscriptions;
        this.invoices = invoices;
        this.events = events;
        this.counters = counters;
        this.organisations = organisations;
        this.invoiceService = invoiceService;
        this.mail = mail;
        this.audit = audit;
        this.transaction = new TransactionTemplate(transactionManager);
        this.clock = clock;
        this.leases = leases;
        this.rolloverEnabled = rolloverEnabled;
        this.dunningEnabled = dunningEnabled;
        this.offsetsDays = parseOffsets(offsetsDays);
    }

    /** Comma list -> sorted distinct non-negative day offsets; junk is ignored. */
    static List<Integer> parseOffsets(String raw) {
        Set<Integer> parsed = new LinkedHashSet<>();
        if (raw != null) {
            for (String part : raw.split(",")) {
                String trimmed = part.trim();
                if (trimmed.isEmpty()) {
                    continue;
                }
                try {
                    int days = Integer.parseInt(trimmed);
                    if (days >= 0) {
                        parsed.add(days);
                    }
                } catch (NumberFormatException ignored) {
                    // Config typo: drop the entry rather than kill the scheduler.
                }
            }
        }
        List<Integer> sorted = new ArrayList<>(parsed);
        sorted.sort(Integer::compareTo);
        return List.copyOf(sorted);
    }

    // ------------------------------------------------------------------
    // Rollover (§H)
    // ------------------------------------------------------------------

    @Scheduled(fixedDelayString = "${truereport.billing.rollover.fixed-delay-ms:3600000}")
    public void scheduledRollover() {
        if (!rolloverEnabled) {
            return;
        }
        try {
            if (!leases.tryAcquire(ROLLOVER_LEASE)) {
                return;
            }
            try {
                RolloverResult result = runRolloverOnce();
                if (result.rolledOver() > 0) {
                    LOG.info("Period rollover: {} subscription(s), {} invoice(s) minted",
                            result.rolledOver(), result.invoicesGenerated());
                }
            } finally {
                leases.release(ROLLOVER_LEASE);
            }
        } catch (RuntimeException exception) {
            LOG.warn("Period rollover failed: {}", exception.getMessage(), exception);
        }
    }

    /** One pass over ended ACTIVE periods; the scheduler and tests both call this. */
    public RolloverResult runRolloverOnce() {
        LocalDateTime now = LocalDateTime.now(clock);
        int rolled = 0;
        int generated = 0;
        for (Subscription candidate : subscriptions
                .findByStatusAndCurrentPeriodEndLessThanEqual(SubscriptionStatus.ACTIVE, now)) {
            RolloverResult unit = unit(candidate.getId(),
                    subscriptionId -> rolloverOne(subscriptionId, now));
            if (unit != null) {
                rolled += unit.rolledOver();
                generated += unit.invoicesGenerated();
            }
        }
        return new RolloverResult(rolled, generated);
    }

    private RolloverResult rolloverOne(UUID subscriptionId, LocalDateTime now) {
        Subscription subscription = subscriptions.findById(subscriptionId).orElse(null);
        // Re-checked inside the transaction: another instance (or a platform
        // action) may have moved the row since the outer query.
        if (subscription == null || !subscription.isPeriodEnded(now)) {
            return new RolloverResult(0, 0);
        }
        UUID organisationId = subscription.getOrganisationId();
        LocalDateTime newStart = subscription.getCurrentPeriodEnd();
        LocalDateTime newEnd = newStart.plusMonths(1);
        subscription.rollPeriod(newStart, newEnd);
        subscriptions.save(subscription);

        LocalDate periodStart = newStart.toLocalDate();
        LocalDate periodEnd = newEnd.minusDays(1).toLocalDate();
        int generated = 0;
        if (!invoices.existsByOrganisationIdAndPeriodStartAndPeriodEnd(organisationId,
                periodStart, periodEnd)) {
            invoiceService.generateForPeriod(organisationId, periodStart, periodEnd);
            generated = 1;
        }
        // M3-02 meter keys are UTC month starts: seed the new period at zero.
        // INSERT IGNORE keeps a month that is still in use untouched.
        counters.insertIfAbsent(organisationId, YearMonth.from(newStart).atDay(1), now);
        events.save(SubscriptionEvent.periodRolledOver(subscriptionId, organisationId,
                periodStart, periodEnd, now));
        audit.recordActor(null, SYSTEM_ACTOR, "SUBSCRIPTION_PERIOD_ROLLED_OVER", "SUBSCRIPTION",
                subscriptionId,
                Map.of("periodStart", periodStart.toString(),
                        "periodEnd", periodEnd.toString()),
                "period ended", organisationId, null);
        return new RolloverResult(1, generated);
    }

    // ------------------------------------------------------------------
    // Dunning (§G.5)
    // ------------------------------------------------------------------

    @Scheduled(fixedDelayString = "${truereport.billing.dunning.fixed-delay-ms:3600000}")
    public void scheduledDunning() {
        if (!dunningEnabled) {
            return;
        }
        try {
            if (!leases.tryAcquire(DUNNING_LEASE)) {
                return;
            }
            try {
                DunningResult result = runDunningOnce();
                if (result.movedToPastDue() > 0 || result.remindersSent() > 0) {
                    LOG.info("Dunning: {} subscription(s) moved to PAST_DUE, {} reminder(s) sent",
                            result.movedToPastDue(), result.remindersSent());
                }
            } finally {
                leases.release(DUNNING_LEASE);
            }
        } catch (RuntimeException exception) {
            LOG.warn("Dunning failed: {}", exception.getMessage(), exception);
        }
    }

    /** One pass over ISSUED past-due invoices; the scheduler and tests both call this. */
    public DunningResult runDunningOnce() {
        LocalDateTime now = LocalDateTime.now(clock);
        int moved = 0;
        int sent = 0;
        for (Invoice candidate : invoices.findByStatus(InvoiceStatus.ISSUED)) {
            DunningResult unit = unit(candidate.getId(), invoiceId -> dunOne(invoiceId, now));
            if (unit != null) {
                moved += unit.movedToPastDue();
                sent += unit.remindersSent();
            }
        }
        return new DunningResult(moved, sent);
    }

    private DunningResult dunOne(UUID invoiceId, LocalDateTime now) {
        Invoice invoice = invoices.findById(invoiceId).orElse(null);
        // Re-checked inside the transaction: the invoice may have been paid or
        // voided since the outer query (PAID/VOID are terminal - no mail).
        if (invoice == null || invoice.getStatus() != InvoiceStatus.ISSUED
                || invoice.getDueAt() == null || invoice.getDueAt().isAfter(now)) {
            return new DunningResult(0, 0);
        }
        int moved = 0;
        Subscription subscription = subscriptions.findById(invoice.getSubscriptionId())
                .orElse(null);
        if (subscription != null && subscription.getStatus() == SubscriptionStatus.ACTIVE) {
            LocalDateTime graceEnd = SubscriptionLifecycle.graceEnd(invoice.getDueAt());
            subscription.markPastDue(graceEnd);
            subscriptions.save(subscription);
            events.save(SubscriptionEvent.pastDue(subscription.getId(),
                    SubscriptionStatus.ACTIVE, graceEnd, now));
            audit.recordActor(null, SYSTEM_ACTOR, "SUBSCRIPTION_PAST_DUE", "SUBSCRIPTION",
                    subscription.getId(),
                    Map.of("status", SubscriptionStatus.PAST_DUE.name(),
                            "from", SubscriptionStatus.ACTIVE.name()),
                    "invoice overdue", subscription.getOrganisationId(), null);
            moved = 1;
        }
        int sent = 0;
        for (int offset : offsetsDays) {
            if (now.isBefore(invoice.getDueAt().plusDays(offset))
                    || alreadyReminded(invoice, offset)) {
                continue;
            }
            Organisation organisation = organisations.findById(invoice.getOrganisationId())
                    .orElse(null);
            String recipient = recipient(organisation);
            if (recipient == null) {
                LOG.warn("Dunning reminder skipped for invoice {}: no billing/contact email",
                        invoice.getId());
                continue;
            }
            DunningMessages.Message message = DunningMessages.reminder(offset,
                    invoice.getNumber(), invoice.getTotalMinor(), invoice.getDueAt());
            if (!mail.send(recipient, message.subject(), message.body())) {
                continue; // No event on failure: the next tick retries.
            }
            events.save(SubscriptionEvent.dunningReminder(invoice.getSubscriptionId(),
                    invoice.getId(), invoice.getNumber(), offset, now));
            audit.recordActor(null, SYSTEM_ACTOR, "DUNNING_REMINDER_SENT", "INVOICE",
                    invoice.getId(), Map.of("offsetDays", offset,
                            "invoiceNumber", invoice.getNumber()),
                    "invoice overdue", invoice.getOrganisationId(), null);
            sent++;
        }
        return new DunningResult(moved, sent);
    }

    /** Exactly-once per invoice+offset: the event payload is the record of the send. */
    private boolean alreadyReminded(Invoice invoice, int offset) {
        String marker = "\"offsetDays\":" + offset + ",\"invoiceId\":\"" + invoice.getId() + "\"";
        return events.findBySubscriptionIdAndEventType(invoice.getSubscriptionId(),
                        SubscriptionEvent.DUNNING_REMINDER)
                .stream()
                .anyMatch(event -> event.getPayloadJson() != null
                        && event.getPayloadJson().contains(marker));
    }

    private static String recipient(Organisation organisation) {
        if (organisation == null) {
            return null;
        }
        String billing = organisation.getBillingEmail();
        if (billing != null && !billing.isBlank()) {
            return billing.trim();
        }
        String contact = organisation.getContactEmail();
        return contact == null || contact.isBlank() ? null : contact.trim();
    }

    // ------------------------------------------------------------------
    // Transaction helper
    // ------------------------------------------------------------------

    /**
     * Runs one unit in its own transaction so one bad row never rolls back the
     * other reminders/invoices of the pass; a failed unit is logged and skipped.
     */
    private <T> T unit(UUID id, java.util.function.Function<UUID, T> work) {
        try {
            return transaction.execute(status -> work.apply(id));
        } catch (RuntimeException exception) {
            LOG.warn("Billing scheduler unit {} failed: {}", id, exception.getMessage());
            return null;
        }
    }
}
