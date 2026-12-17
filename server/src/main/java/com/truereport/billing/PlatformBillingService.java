package com.truereport.billing;

import com.truereport.billing.api.BillingDtos.BillingPlanDto;
import com.truereport.billing.api.BillingDtos.BillingUsageDto;
import com.truereport.billing.api.BillingDtos.OrganisationBillingPageDto;
import com.truereport.billing.api.BillingDtos.OrganisationBillingSummaryDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.web.PageValidator;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembershipRepository;
import com.truereport.tenancy.OrganisationRepository;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Locale;
import java.util.UUID;

/**
 * M3-07: the platform billing console's read model (spec M3-billing §F/§I).
 * Lists every organisation subscription with its plan, lifecycle state,
 * period and meters, serves one organisation's detail, and the read-only plan
 * catalogue. Every write stays in {@link InvoiceService} (issue / record
 * payment / void) - this service has no mutation method.
 *
 * <p>The HTTP matcher for {@code /api/v1/platform/billing/**} is OWNER+BILLING
 * (M2-01), so SUPPORT_RO cannot read this console even though §I calls the
 * support role read-only "everywhere": the billing sub-path is deliberately
 * narrower (confirmed by the M3-03 authz test).
 */
@Service
public class PlatformBillingService {

    private final SubscriptionRepository subscriptions;
    private final PlanRepository plans;
    private final UsageService usage;
    private final OrganisationMembershipRepository seats;
    private final OrganisationRepository organisations;
    private final EntitlementService entitlements;

    public PlatformBillingService(SubscriptionRepository subscriptions, PlanRepository plans,
                                  UsageService usage, OrganisationMembershipRepository seats,
                                  OrganisationRepository organisations,
                                  EntitlementService entitlements) {
        this.subscriptions = subscriptions;
        this.plans = plans;
        this.usage = usage;
        this.seats = seats;
        this.organisations = organisations;
        this.entitlements = entitlements;
    }

    /** §F/§I: the seeded plan tiers, read-only in this card (plan editing is not M3-07). */
    @Transactional(readOnly = true)
    public List<BillingPlanDto> plans() {
        return plans.findByActiveTrueOrderBySortOrderAsc().stream()
                .map(PlatformBillingService::planDto)
                .toList();
    }

    /** §F: paged organisation subscriptions, optionally filtered by lifecycle status. */
    @Transactional(readOnly = true)
    public OrganisationBillingPageDto subscriptions(String status, int page, int size) {
        PageValidator.ValidatedPage validated = PageValidator.validate(page, size);
        PageRequest pageable = PageRequest.of(validated.page(), validated.size());
        Page<Subscription> result = status == null || status.isBlank()
                ? subscriptions.findAllByOrderByCreatedAtDesc(pageable)
                : subscriptions.findByStatusOrderByCreatedAtDesc(parseStatus(status), pageable);
        return new OrganisationBillingPageDto(
                result.getContent().stream().map(this::summary).toList(),
                result.getTotalElements(), validated.page(), validated.size());
    }

    /** §F: one organisation's subscription detail; an unknown id is a neutral 404. */
    @Transactional(readOnly = true)
    public OrganisationBillingSummaryDto subscription(UUID organisationId) {
        return summary(subscriptions.findByOrganisationId(organisationId)
                .orElseThrow(ApiException::notFound));
    }

    /**
     * Shared mapping for the list and the detail. The rows are a platform
     * console page (dozens, not thousands), so per-row reads stay simple
     * instead of a hand-tuned projection; one counter read serves three
     * meters and seats stay the M3-02 distinct-user count.
     */
    private OrganisationBillingSummaryDto summary(Subscription subscription) {
        UUID organisationId = subscription.getOrganisationId();
        Organisation organisation = organisations.findById(organisationId)
                .orElseThrow(() -> new IllegalStateException(
                        "Subscription " + subscription.getId()
                                + " references a missing organisation"));
        Plan plan = plans.findById(subscription.getPlanId())
                .orElseThrow(() -> new IllegalStateException(
                        "Subscription " + subscription.getId()
                                + " references a missing plan"));
        UsageCounter counter = usage.current(organisationId).orElse(null);
        int jobs = counter == null ? 0 : counter.getJobsCreated();
        long jobsOverage = Math.max(0, jobs - plan.getIncludedJobsMonthly());
        return new OrganisationBillingSummaryDto(organisationId, organisation.getName(),
                subscription.getStatus().name(), subscription.getCurrentPeriodStart(),
                subscription.getCurrentPeriodEnd(), subscription.getTrialEndsAt(),
                subscription.getGraceEndsAt(), entitlements.isSuspended(organisationId),
                planDto(plan),
                new BillingUsageDto(seats.countActiveSeatUsers(organisationId), jobs,
                        counter == null ? 0 : counter.getDeliveriesSent(),
                        counter == null ? 0 : counter.getStorageBytesSnapshot(),
                        jobsOverage,
                        jobsOverage * InvoiceService.OVERAGE_JOB_PRICE_MINOR));
    }

    static BillingPlanDto planDto(Plan plan) {
        return new BillingPlanDto(plan.getId(), plan.getCode(), plan.getName(),
                plan.getPriceMinor(), plan.getCurrency(), plan.getVatRateBps(),
                plan.getIncludedSeats(), plan.getIncludedBranches(),
                plan.getIncludedJobsMonthly(), plan.getStorageSoftBytes(),
                plan.getDeliveriesSoftMonthly());
    }

    private static SubscriptionStatus parseStatus(String raw) {
        try {
            return SubscriptionStatus.valueOf(raw.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_STATUS_FILTER",
                    "error.filter.invalid", "Invalid subscription status filter");
        }
    }
}
