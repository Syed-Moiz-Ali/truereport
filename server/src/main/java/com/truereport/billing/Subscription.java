package com.truereport.billing;

import com.truereport.shared.persistence.BaseEntity;
import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M3-01: one subscription per organisation (spec M3-billing §D
 * {@code subscriptions}; UNIQUE organisation_id in V174).
 *
 * <p>For TRIALING rows the trial is the first period, so
 * {@code currentPeriodEnd == trialEndsAt}; ACTIVE rows carry the billing
 * period and PAST_DUE rows the grace deadline. Status transitions and the
 * event trail land in later cards (M3-05 dunning, M3-07 console).
 */
@Entity
@Table(name = "subscriptions")
public class Subscription extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "organisation_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationId;

    @Column(name = "plan_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID planId;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 24)
    private SubscriptionStatus status;

    @Column(name = "current_period_start", nullable = false)
    private LocalDateTime currentPeriodStart;

    @Column(name = "current_period_end", nullable = false)
    private LocalDateTime currentPeriodEnd;

    @Column(name = "trial_ends_at")
    private LocalDateTime trialEndsAt;

    @Column(name = "grace_ends_at")
    private LocalDateTime graceEndsAt;

    @Column(name = "provider", nullable = false, length = 24)
    private String provider = "MANUAL";

    @Column(name = "gateway_ref", length = 120)
    private String gatewayRef;

    protected Subscription() {
    }

    public Subscription(UUID organisationId, UUID planId, SubscriptionStatus status,
                        LocalDateTime currentPeriodStart, LocalDateTime currentPeriodEnd,
                        LocalDateTime trialEndsAt, LocalDateTime graceEndsAt) {
        this.organisationId = organisationId;
        this.planId = planId;
        this.status = status;
        this.currentPeriodStart = currentPeriodStart;
        this.currentPeriodEnd = currentPeriodEnd;
        this.trialEndsAt = trialEndsAt;
        this.graceEndsAt = graceEndsAt;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    /** §G.4: trial over - SUSPENDED unless the platform issued the first invoice. */
    public boolean isTrialExpired(LocalDateTime now) {
        return status == SubscriptionStatus.TRIALING
                && SubscriptionLifecycle.expired(trialEndsAt, now);
    }

    /** §G.5/decision #9: PAST_DUE and the 14-day grace is over - block starts. */
    public boolean isGraceExpired(LocalDateTime now) {
        return status == SubscriptionStatus.PAST_DUE
                && SubscriptionLifecycle.expired(graceEndsAt, now);
    }

    public UUID getId() {
        return id;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public UUID getPlanId() {
        return planId;
    }

    public SubscriptionStatus getStatus() {
        return status;
    }

    public LocalDateTime getCurrentPeriodStart() {
        return currentPeriodStart;
    }

    public LocalDateTime getCurrentPeriodEnd() {
        return currentPeriodEnd;
    }

    public LocalDateTime getTrialEndsAt() {
        return trialEndsAt;
    }

    public LocalDateTime getGraceEndsAt() {
        return graceEndsAt;
    }

    public String getProvider() {
        return provider;
    }

    public String getGatewayRef() {
        return gatewayRef;
    }
}
