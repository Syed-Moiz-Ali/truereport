package com.truereport.billing;

import com.truereport.tenancy.OrganisationCreatedEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.UUID;

/**
 * M3-01: subscription foundation (spec M3-billing §E). Reads the organisation's
 * subscription and starts the 14-day Starter trial on organisation creation.
 * Entitlement checks, counters and period rollover are later cards (M3-02..05).
 */
@Service
public class SubscriptionService {

    private final SubscriptionRepository subscriptions;
    private final PlanRepository plans;
    private final SubscriptionEventRepository events;

    public SubscriptionService(SubscriptionRepository subscriptions, PlanRepository plans,
                               SubscriptionEventRepository events) {
        this.subscriptions = subscriptions;
        this.plans = plans;
        this.events = events;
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
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        LocalDateTime trialEnd = SubscriptionLifecycle.trialEnd(now);
        Subscription saved = subscriptions.save(new Subscription(organisationId,
                starter.getId(), SubscriptionStatus.TRIALING, now, trialEnd, trialEnd, null));
        events.save(SubscriptionEvent.started(saved.getId(), starter.getCode(), now));
        return saved;
    }
}
