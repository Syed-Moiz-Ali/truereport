package com.truereport.billing;

import com.truereport.shared.error.ApiException;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembershipRepository;
import com.truereport.tenancy.OrganisationRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

/**
 * M3-02 entitlement checks (spec M3-billing §C/§E/§F/§G; JC-08 core).
 *
 * <p>Reads subscription + plan + usage counter and answers three questions:
 * may this organisation create a job, add a seat, publish? Suspension
 * (decision #9) is a 403 {@code SUBSCRIPTION_SUSPENDED}; a hard-meter overage is
 * a 402 with the specific limit code and a {@code usage} payload
 * {limit, used, planCode}. Storage and deliveries are soft - they only flag.
 *
 * <p>Suspension is derived lazily: an explicit SUSPENDED/CANCELLED row, a
 * PAST_DUE row past its grace deadline, or a DISABLED organisation blocks.
 * Trial expiry is deliberately NOT enforced here - §G.4's TRIALING ->
 * SUSPENDED transition is the dunning scheduler (M3-05) / sweep (M3-04), so
 * this card never guesses a state the lifecycle has not moved to.
 *
 * <p>Missing billing data (no subscription row) fails open: every organisation
 * gets one from the org-create hook or the V174 backfill, so an absent row is a
 * fixture/data anomaly, not a customer state - blocking would take working
 * tenants down instead of enforcing a limit.
 */
@Service
public class EntitlementService {

    /** ONLINE creates enforce the hard job meter; REPLAY (offline) creates are accepted and flagged (§C/§G.3). */
    public enum JobCreateContext {
        ONLINE,
        REPLAY
    }

    /** Soft meters (§G.11): warned and flagged, never blocked. */
    public enum Meter {
        DELIVERIES,
        STORAGE
    }

    /** M5-05 §G.6: the SMS channel's plan reasons, also stored as delivery error codes. */
    public static final String SMS_BLOCK_FEATURE = "PLAN_FEATURE_DISABLED";
    public static final String SMS_BLOCK_CAP = "PLAN_CAP";

    /** M5-06 §G.6: the WhatsApp channel's plan reasons, same wire codes as SMS. */
    public static final String WHATSAPP_BLOCK_FEATURE = "PLAN_FEATURE_DISABLED";
    public static final String WHATSAPP_BLOCK_CAP = "PLAN_CAP";

    /** M5-07: push is a plan feature only (no monthly cap - it is not a report delivery). */
    public static final String PUSH_BLOCK_FEATURE = "PLAN_FEATURE_DISABLED";

    /** Machine-readable payload attached to a limit error (§F: {limit, used, planCode}). */
    public record Usage(long limit, long used, String planCode) {
    }

    /** Result of the job meter check; {@code overLimit} is only ever true for REPLAY. */
    public record JobCreateDecision(boolean overLimit, int used, int limit, String planCode) {
    }

    public record MeterStatus(Meter meter, long used, long limit) {
        public boolean overLimit() {
            return used >= limit;
        }

        /** §G.11 warning band starts at 80% of the allowance. */
        public boolean warning() {
            return limit > 0 && used * 100 >= limit * 80;
        }
    }

    private final SubscriptionRepository subscriptions;
    private final PlanRepository plans;
    private final SubscriptionEventRepository events;
    private final UsageService usage;
    private final OrganisationRepository organisations;
    private final OrganisationMembershipRepository seats;
    private final Clock clock;
    /**
     * §M rollout kill switch for operators (default true). Tests set it false
     * because the shared test database carries far more accumulated accounts
     * than any plan allowance; the enforcement tests opt back in explicitly.
     */
    private final boolean enforcementEnabled;

    public EntitlementService(SubscriptionRepository subscriptions,
                              PlanRepository plans,
                              SubscriptionEventRepository events,
                              UsageService usage,
                              OrganisationRepository organisations,
                              OrganisationMembershipRepository seats,
                              Clock clock,
                              @org.springframework.beans.factory.annotation.Value(
                                      "${truereport.billing.enforcement.enabled:true}")
                              boolean enforcementEnabled) {
        this.subscriptions = subscriptions;
        this.plans = plans;
        this.events = events;
        this.usage = usage;
        this.organisations = organisations;
        this.seats = seats;
        this.clock = clock;
        this.enforcementEnabled = enforcementEnabled;
    }

    /** Decision #9 lock state (see class javadoc for the exact rule). */
    @Transactional(readOnly = true)
    public boolean isSuspended(UUID organisationId) {
        Organisation organisation = organisations.findById(organisationId).orElse(null);
        Subscription subscription =
                subscriptions.findByOrganisationId(organisationId).orElse(null);
        return blocked(organisation, subscription, LocalDateTime.now(clock));
    }

    /**
     * Job meter + suspension. ONLINE over the limit -> 402 JOB_LIMIT_EXCEEDED;
     * REPLAY over the limit -> accepted and flagged once per period (§C, D-J4).
     * Suspended -> 403 SUBSCRIPTION_SUSPENDED for both contexts.
     */
    @Transactional
    public JobCreateDecision checkJobCreate(UUID organisationId, JobCreateContext context) {
        if (!enforcementEnabled) {
            return new JobCreateDecision(false, 0, Integer.MAX_VALUE, null);
        }
        Subscription subscription = requireUsableSubscription(organisationId);
        Plan plan = plan(subscription).orElse(null);
        if (plan == null) {
            return new JobCreateDecision(false, 0, Integer.MAX_VALUE, null);
        }
        int used = usage.jobsCreated(organisationId);
        int limit = plan.getIncludedJobsMonthly();
        if (used >= limit) {
            if (context == JobCreateContext.REPLAY) {
                flagOverLimit(subscription, "JOBS", used, limit, plan.getCode());
                return new JobCreateDecision(true, used, limit, plan.getCode());
            }
            throw limitExceeded("JOB_LIMIT_EXCEEDED", "error.billing.jobLimitExceeded",
                    "The monthly job limit is reached", used, limit, plan.getCode());
        }
        return new JobCreateDecision(false, used, limit, plan.getCode());
    }

    /** Seat meter (§G.2): unique ACTIVE users across the org, hard limit. */
    @Transactional
    public void checkSeatCreate(UUID organisationId) {
        if (!enforcementEnabled) {
            return;
        }
        Subscription subscription = requireUsableSubscription(organisationId);
        Plan plan = plan(subscription).orElse(null);
        if (plan == null) {
            return;
        }
        long used = seats.countActiveSeatUsers(organisationId);
        int limit = plan.getIncludedSeats();
        if (used >= limit) {
            throw limitExceeded("SEAT_LIMIT_EXCEEDED", "error.billing.seatLimitExceeded",
                    "The seat limit is reached", used, limit, plan.getCode());
        }
    }

    /** Decision #9: new publishing is blocked while suspended; existing public links are untouched. */
    @Transactional
    public void checkPublish(UUID organisationId) {
        if (!enforcementEnabled) {
            return;
        }
        requireUsableSubscription(organisationId);
    }

    /**
     * Soft meter read (§G.11): never throws, never blocks. Flags USAGE_OVER_LIMIT
     * once per period when the allowance is reached and returns the status for
     * the caller's warning.
     */
    @Transactional
    public Optional<MeterStatus> checkSoftMeter(UUID organisationId, Meter meter) {
        Subscription subscription =
                subscriptions.findByOrganisationId(organisationId).orElse(null);
        Plan plan = plan(subscription).orElse(null);
        if (plan == null) {
            return Optional.empty();
        }
        long used = meter == Meter.DELIVERIES
                ? usage.deliveriesSent(organisationId)
                : usage.storageBytes(organisationId);
        long limit = meter == Meter.DELIVERIES
                ? plan.getDeliveriesSoftMonthly()
                : plan.getStorageSoftBytes();
        MeterStatus status = new MeterStatus(meter, used, limit);
        if (status.overLimit()) {
            flagOverLimit(subscription, meter.name(), used, limit, plan.getCode());
        }
        return Optional.of(status);
    }

    // ---------------------------------------------------------------- internal

    /**
     * M5-05 §G.6: SMS is available only when the plan includes it and the
     * monthly delivery allowance is not used up. Returns null when the send
     * may proceed, otherwise the reason code ({@link #SMS_BLOCK_FEATURE} or
     * {@link #SMS_BLOCK_CAP}). Missing billing data fails open like every
     * other check here; the operator kill switch disables the gate.
     */
    @Transactional(readOnly = true)
    public String smsBlockReason(UUID organisationId) {
        return deliveryChannelBlockReason(organisationId, Plan::isSmsEnabled,
                SMS_BLOCK_FEATURE, SMS_BLOCK_CAP);
    }

    /**
     * M5-06 §G.6: WhatsApp twin of {@link #smsBlockReason(UUID)} on the
     * {@code whatsapp_enabled} plan feature - Enterprise by default.
     */
    @Transactional(readOnly = true)
    public String whatsappBlockReason(UUID organisationId) {
        return deliveryChannelBlockReason(organisationId, Plan::isWhatsappEnabled,
                WHATSAPP_BLOCK_FEATURE, WHATSAPP_BLOCK_CAP);
    }

    /**
     * M5-07: push is available only when the plan includes it. Unlike report
     * delivery there is no monthly cap (a push is not a delivery), so only the
     * feature switch is checked; missing billing data fails open and the
     * operator kill switch disables the gate.
     */
    @Transactional(readOnly = true)
    public String pushBlockReason(UUID organisationId) {
        if (!enforcementEnabled || organisationId == null) {
            return null;
        }
        Subscription subscription =
                subscriptions.findByOrganisationId(organisationId).orElse(null);
        Plan plan = plan(subscription).orElse(null);
        if (plan == null) {
            return null;
        }
        return plan.isPushEnabled() ? null : PUSH_BLOCK_FEATURE;
    }

    private String deliveryChannelBlockReason(UUID organisationId,
                                              java.util.function.Predicate<Plan> featureEnabled,
                                              String featureReason, String capReason) {
        if (!enforcementEnabled || organisationId == null) {
            return null;
        }
        Subscription subscription =
                subscriptions.findByOrganisationId(organisationId).orElse(null);
        Plan plan = plan(subscription).orElse(null);
        if (plan == null) {
            return null;
        }
        if (!featureEnabled.test(plan)) {
            return featureReason;
        }
        if (usage.deliveriesSent(organisationId) >= plan.getDeliveriesSoftMonthly()) {
            return capReason;
        }
        return null;
    }

    private static boolean blocked(Organisation organisation, Subscription subscription,
                                   LocalDateTime now) {
        if (organisation != null && !"ACTIVE".equals(organisation.getStatus())) {
            return true;
        }
        if (subscription == null) {
            return false;
        }
        return subscription.getStatus().isSuspended()
                || subscription.getStatus().isTerminal()
                || subscription.isGraceExpired(now);
    }

    private Subscription requireUsableSubscription(UUID organisationId) {
        Organisation organisation = organisations.findById(organisationId).orElse(null);
        Subscription subscription =
                subscriptions.findByOrganisationId(organisationId).orElse(null);
        if (blocked(organisation, subscription, LocalDateTime.now(clock))) {
            throw new ApiException(HttpStatus.FORBIDDEN, "SUBSCRIPTION_SUSPENDED",
                    "error.billing.subscriptionSuspended",
                    "The organisation's subscription is suspended");
        }
        return subscription;
    }

    private Optional<Plan> plan(Subscription subscription) {
        return subscription == null ? Optional.empty()
                : plans.findById(subscription.getPlanId());
    }

    private void flagOverLimit(Subscription subscription, String meter, long used, long limit,
                               String planCode) {
        LocalDate periodStart = usage.currentPeriodStart();
        if (events.existsBySubscriptionIdAndEventTypeAndOccurredAtAfter(
                subscription.getId(), SubscriptionEvent.USAGE_OVER_LIMIT,
                periodStart.atStartOfDay())) {
            return;
        }
        events.save(SubscriptionEvent.usageOverLimit(subscription.getId(), meter, used, limit,
                planCode, LocalDateTime.now(clock)));
    }

    private static ApiException limitExceeded(String code, String messageKey, String message,
                                              long used, long limit, String planCode) {
        return new ApiException(HttpStatus.PAYMENT_REQUIRED, code, messageKey, message)
                .property("usage", new Usage(limit, used, planCode));
    }
}
