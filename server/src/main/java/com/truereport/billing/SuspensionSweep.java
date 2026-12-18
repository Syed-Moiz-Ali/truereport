package com.truereport.billing;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.leases.WorkerLeaseService;
import com.truereport.tenancy.OrganisationRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.LocalDateTime;
import java.util.Map;

/**
 * M3-04: subscription lifecycle sweep (spec M3-billing §C/§G.4/§G.5/§H,
 * decision #9). Moves deadline-passed subscriptions forward -
 * TRIALING -> PAST_DUE (grace starts at trial end + 14 days) and
 * PAST_DUE -> SUSPENDED (grace exhausted) - appending one
 * {@code subscription_events} row and one {@code platform_audit_events} row
 * per transition. The sweep only flips status: enforcement stays in
 * {@link EntitlementService}, public report links never consult billing, and
 * reactivation is payment-driven ({@link SubscriptionService#reactivateIfSettled}).
 *
 * <p>§G.4's "trial end -> SUSPENDED unless invoice issued" is implemented as
 * the softer, testable §G.5 path the card specifies: trial end starts the
 * same 14-day grace as a due invoice, and suspension follows the grace. A
 * customer therefore always gets the grace window to pay before decision #9
 * blocks new work.
 *
 * <p>Idempotent by construction: each transition is guarded by the row's
 * current status and deadline, so a re-run finds nothing to move, and the
 * optimistic {@code @Version} column arbitrates a race between instances.
 * CANCELLED is terminal and never selected. ACTIVE -> PAST_DUE (an unpaid
 * invoice at its due date) belongs to the dunning/period scheduler (M3-05)
 * because only the invoice knows the due date.
 *
 * <p>One short transaction per sweep pass (repo scheduler pattern from
 * {@code ContentTranslationWorker}); the M6-05 worker lease
 * {@value #WORKER_LEASE} keeps a second app instance from running the same
 * tick. Toggle: {@code truereport.billing.sweep.enabled} (default true),
 * cadence {@code truereport.billing.sweep.fixed-delay-ms} (default 1h).
 */
@Service
public class SuspensionSweep {

    private static final Logger LOG = LoggerFactory.getLogger(SuspensionSweep.class);

    /** Audit actor for deadline-driven transitions: no human triggered them. */
    static final String SYSTEM_ACTOR = "SYSTEM";

    /** M6-05 lease unit: one sweep tick per instance at a time. */
    static final String WORKER_LEASE = "suspension-sweep";

    public record SweepResult(int movedToPastDue, int suspended) {
    }

    private final SubscriptionRepository subscriptions;
    private final SubscriptionEventRepository events;
    private final OrganisationRepository organisations;
    private final FieldAuditService audit;
    private final TransactionTemplate transaction;
    private final Clock clock;
    private final WorkerLeaseService leases;
    private final boolean enabled;

    public SuspensionSweep(SubscriptionRepository subscriptions,
                           SubscriptionEventRepository events,
                           OrganisationRepository organisations,
                           FieldAuditService audit,
                           PlatformTransactionManager transactionManager,
                           Clock clock,
                           WorkerLeaseService leases,
                           @Value("${truereport.billing.sweep.enabled:true}") boolean enabled) {
        this.subscriptions = subscriptions;
        this.events = events;
        this.organisations = organisations;
        this.audit = audit;
        this.transaction = new TransactionTemplate(transactionManager);
        this.clock = clock;
        this.leases = leases;
        this.enabled = enabled;
    }

    @Scheduled(fixedDelayString = "${truereport.billing.sweep.fixed-delay-ms:3600000}")
    public void scheduled() {
        if (!enabled) {
            return;
        }
        try {
            if (!leases.tryAcquire(WORKER_LEASE)) {
                return;
            }
            try {
                SweepResult result = runOnce();
                if (result.movedToPastDue() > 0 || result.suspended() > 0) {
                    LOG.info("Subscription sweep: {} moved to PAST_DUE, {} suspended",
                            result.movedToPastDue(), result.suspended());
                }
            } finally {
                leases.release(WORKER_LEASE);
            }
        } catch (RuntimeException exception) {
            LOG.warn("Subscription sweep failed: {}", exception.getMessage(), exception);
        }
    }

    /** One pass over TRIALING then PAST_DUE rows; the scheduler and tests both call this. */
    public SweepResult runOnce() {
        SweepResult result = transaction.execute(status -> sweep(LocalDateTime.now(clock)));
        return result == null ? new SweepResult(0, 0) : result;
    }

    private SweepResult sweep(LocalDateTime now) {
        int pastDue = 0;
        for (Subscription subscription : subscriptions.findByStatus(SubscriptionStatus.TRIALING)) {
            if (isDemo(subscription) || !subscription.isTrialExpired(now)) {
                continue;
            }
            LocalDateTime graceEnd = SubscriptionLifecycle.graceEnd(subscription.getTrialEndsAt());
            SubscriptionStatus from = subscription.getStatus();
            subscription.markPastDue(graceEnd);
            subscriptions.save(subscription);
            events.save(SubscriptionEvent.pastDue(subscription.getId(), from, graceEnd, now));
            audit.recordActor(null, SYSTEM_ACTOR, "SUBSCRIPTION_PAST_DUE", "SUBSCRIPTION",
                    subscription.getId(),
                    Map.of("status", SubscriptionStatus.PAST_DUE.name(), "from", from.name()),
                    "trial expired", subscription.getOrganisationId(), null);
            pastDue++;
        }
        int suspended = 0;
        // Re-queried after the first phase: Hibernate flushes those updates
        // before this query, so a late sweep can move trial -> grace ->
        // suspended in one pass instead of waiting for the next tick.
        for (Subscription subscription : subscriptions.findByStatus(SubscriptionStatus.PAST_DUE)) {
            if (isDemo(subscription) || !subscription.isGraceExpired(now)) {
                continue;
            }
            subscription.suspend();
            subscriptions.save(subscription);
            events.save(SubscriptionEvent.suspended(subscription.getId(), now));
            audit.recordActor(null, SYSTEM_ACTOR, "SUBSCRIPTION_SUSPENDED", "SUBSCRIPTION",
                    subscription.getId(),
                    Map.of("status", SubscriptionStatus.SUSPENDED.name(),
                            "from", SubscriptionStatus.PAST_DUE.name()),
                    "grace exhausted", subscription.getOrganisationId(), null);
            suspended++;
        }
        return new SweepResult(pastDue, suspended);
    }

    /**
     * M7-04: the demo tenant is a sales fixture, not a customer - it never
     * leaves its trial through the sweep (the flag decides, not the slug).
     */
    private boolean isDemo(Subscription subscription) {
        return organisations.existsByIdAndIsDemoTrue(subscription.getOrganisationId());
    }
}
