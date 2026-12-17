package com.truereport.billing;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.outbox.OutboxWriter;
import com.truereport.tenancy.OrganisationCreatedEvent;
import com.truereport.webhook.WebhookEventType;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDateTime;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

/**
 * Subscription lifecycle service (spec M3-billing §E, decisions #9). M3-01:
 * reads the organisation's subscription and starts the 14-day Starter trial
 * on organisation creation. M3-04: reactivates a PAST_DUE/SUSPENDED
 * subscription once a payment settles the balance (the sweep in
 * {@link SuspensionSweep} drives the opposite direction; period rollover and
 * dunning stay in M3-05).
 */
@Service
public class SubscriptionService {

    private final SubscriptionRepository subscriptions;
    private final PlanRepository plans;
    private final SubscriptionEventRepository events;
    private final InvoiceRepository invoices;
    private final FieldAuditService audit;
    private final Clock clock;
    private final OutboxWriter outbox;

    public SubscriptionService(SubscriptionRepository subscriptions, PlanRepository plans,
                               SubscriptionEventRepository events, InvoiceRepository invoices,
                               FieldAuditService audit, Clock clock, OutboxWriter outbox) {
        this.subscriptions = subscriptions;
        this.plans = plans;
        this.events = events;
        this.invoices = invoices;
        this.audit = audit;
        this.clock = clock;
        this.outbox = outbox;
    }

    /** The organisation's subscription, or empty when none exists yet. */
    @Transactional(readOnly = true)
    public Optional<Subscription> findForOrg(UUID organisationId) {
        return subscriptions.findByOrganisationId(organisationId);
    }

    /**
     * §E org-create hook: synchronous listener, so it joins the creating
     * transaction (publisher is {@code OrganisationService.create} and the
     * other org-creation paths).
     */
    @EventListener
    @Transactional
    public void onOrganisationCreated(OrganisationCreatedEvent event) {
        startTrial(event.organisationId());
    }

    /**
     * Starts the Starter trial once per organisation. Idempotent: an existing
     * subscription is returned unchanged (the UNIQUE organisation FK is the
     * final arbiter under a race).
     */
    @Transactional
    public Subscription startTrial(UUID organisationId) {
        Optional<Subscription> existing = subscriptions.findByOrganisationId(organisationId);
        if (existing.isPresent()) {
            return existing.get();
        }
        Plan starter = plans.findByCode(Plan.STARTER_CODE)
                .orElseThrow(() -> new IllegalStateException(
                        "Starter plan missing - V174 billing seed not applied"));
        LocalDateTime now = LocalDateTime.now(clock);
        LocalDateTime trialEnd = SubscriptionLifecycle.trialEnd(now);
        Subscription saved = subscriptions.save(new Subscription(organisationId,
                starter.getId(), SubscriptionStatus.TRIALING, now, trialEnd, trialEnd, null));
        events.save(SubscriptionEvent.started(saved.getId(), starter.getCode(), now));
        outbox.publish("SUBSCRIPTION", saved.getId().toString(),
                WebhookEventType.SUBSCRIPTION_CHANGED, organisationId,
                java.util.Map.of("subscriptionId", saved.getId().toString(),
                        "planCode", starter.getCode(),
                        "status", SubscriptionStatus.TRIALING.name()));
        return saved;
    }

    /**
     * M3-04/decision #9: a payment that settles an invoice reactivates a
     * PAST_DUE or SUSPENDED subscription when no other ISSUED invoice is
     * outstanding ("reactivation on payment resumes all three" - publishing,
     * jobs, users). Called by {@code InvoiceService} inside the payment
     * transaction; CANCELLED is terminal and ACTIVE/TRIALING are untouched.
     * Returns true when a transition happened.
     */
    @Transactional
    public boolean reactivateIfSettled(UUID subscriptionId, UUID actorUserId, String actorRole) {
        Subscription subscription = subscriptions.findById(subscriptionId).orElse(null);
        if (subscription == null || !subscription.getStatus().isReactivatable()) {
            return false;
        }
        if (invoices.existsBySubscriptionIdAndStatus(subscriptionId, InvoiceStatus.ISSUED)) {
            return false;
        }
        SubscriptionStatus from = subscription.getStatus();
        LocalDateTime now = LocalDateTime.now(clock);
        subscription.reactivate();
        subscriptions.save(subscription);
        events.save(SubscriptionEvent.reactivated(subscriptionId, from, now));
        audit.recordActor(actorUserId, actorRole, "SUBSCRIPTION_REACTIVATED", "SUBSCRIPTION",
                subscriptionId,
                Map.of("status", SubscriptionStatus.ACTIVE.name(), "from", from.name()),
                "payment settled", subscription.getOrganisationId(), null);
        outbox.publish("SUBSCRIPTION", subscriptionId.toString(),
                WebhookEventType.SUBSCRIPTION_CHANGED, subscription.getOrganisationId(),
                Map.of("subscriptionId", subscriptionId.toString(),
                        "from", from.name(),
                        "status", SubscriptionStatus.ACTIVE.name()));
        return true;
    }
}
