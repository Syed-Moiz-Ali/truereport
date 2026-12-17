package com.truereport.billing;

import com.truereport.billing.api.BillingDtos.BillingPlanDto;
import com.truereport.billing.api.BillingDtos.BillingUsageDto;
import com.truereport.billing.api.BillingDtos.CustomerBillingSummaryDto;
import com.truereport.billing.api.BillingDtos.InvoiceDetailDto;
import com.truereport.billing.api.BillingDtos.InvoicePageDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.OrgPermission;
import com.truereport.tenancy.OrganisationMembershipRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

/**
 * M3-06: the customer side of billing (spec M3-billing §F/§I, decision #5) -
 * read-only. The organisation always comes from the session token, never from
 * the request, and the gate is the M2-02 {@link OrgPermission#BILLING_VIEW}
 * (ORG_OWNER/ORG_ADMIN yes, AREA_MANAGER no per §J/D6). No write method exists
 * here on purpose: customers can never change billing resources (§G.1).
 *
 * <p>Endpoints live under {@code /api/v1/org/**} per §F, not under
 * {@code /workshop/**}: the workshop matcher is WORKSHOP_ADMIN-only, so an
 * org-role user would be rejected before the permission check could run.
 * {@code /org/**} is only {@code authenticated()} in SecurityConfig, which
 * makes this service's {@code requireOrgPermission} the first real M2-02
 * enforcement site.
 */
@Service
public class CustomerBillingService {

    private final SubscriptionRepository subscriptions;
    private final PlanRepository plans;
    private final UsageService usage;
    private final OrganisationMembershipRepository seats;
    private final InvoiceService invoices;
    private final InvoiceRepository invoiceRepository;
    private final EntitlementService entitlements;

    public CustomerBillingService(SubscriptionRepository subscriptions, PlanRepository plans,
                                  UsageService usage, OrganisationMembershipRepository seats,
                                  InvoiceService invoices, InvoiceRepository invoiceRepository,
                                  EntitlementService entitlements) {
        this.subscriptions = subscriptions;
        this.plans = plans;
        this.usage = usage;
        this.seats = seats;
        this.invoices = invoices;
        this.invoiceRepository = invoiceRepository;
        this.entitlements = entitlements;
    }

    /** §F: plan, subscription state, deadlines and the four meters. */
    @Transactional(readOnly = true)
    public CustomerBillingSummaryDto summary(CurrentUser actor) {
        UUID organisationId = requireBillingView(actor);
        Subscription subscription = subscriptions.findByOrganisationId(organisationId)
                .orElseThrow(ApiException::notFound);
        Plan plan = plans.findById(subscription.getPlanId())
                .orElseThrow(() -> new IllegalStateException(
                        "Subscription " + subscription.getId() + " references a missing plan"));
        int jobs = usage.jobsCreated(organisationId);
        long jobsOverage = Math.max(0, jobs - plan.getIncludedJobsMonthly());
        return new CustomerBillingSummaryDto(organisationId, subscription.getStatus().name(),
                subscription.getCurrentPeriodStart(), subscription.getCurrentPeriodEnd(),
                subscription.getTrialEndsAt(), subscription.getGraceEndsAt(),
                entitlements.isSuspended(organisationId),
                new BillingPlanDto(plan.getId(), plan.getCode(), plan.getName(),
                        plan.getPriceMinor(), plan.getCurrency(), plan.getVatRateBps(),
                        plan.getIncludedSeats(), plan.getIncludedBranches(),
                        plan.getIncludedJobsMonthly(), plan.getStorageSoftBytes(),
                        plan.getDeliveriesSoftMonthly()),
                new BillingUsageDto(seats.countActiveSeatUsers(organisationId), jobs,
                        usage.deliveriesSent(organisationId), usage.storageBytes(organisationId),
                        jobsOverage,
                        jobsOverage * InvoiceService.OVERAGE_JOB_PRICE_MINOR));
    }

    /** §F: the organisation's invoices, newest first. */
    @Transactional(readOnly = true)
    public InvoicePageDto invoices(CurrentUser actor, int page, int size) {
        return invoices.list(requireBillingView(actor), page, size);
    }

    /** §F: invoice detail - a foreign organisation's id is a neutral 404. */
    @Transactional(readOnly = true)
    public InvoiceDetailDto invoice(CurrentUser actor, UUID invoiceId) {
        requireOwned(requireBillingView(actor), invoiceId);
        return invoices.detail(invoiceId);
    }

    /** §F/§J: authenticated PDF for an entitled role, org-scoped. */
    @Transactional(readOnly = true)
    public InvoiceService.InvoicePdf pdf(CurrentUser actor, UUID invoiceId) {
        requireOwned(requireBillingView(actor), invoiceId);
        return invoices.pdf(invoiceId);
    }

    /** M2-02 gate; the org is always the session's, never a request parameter. */
    private static UUID requireBillingView(CurrentUser actor) {
        actor.requireOrgPermission(OrgPermission.BILLING_VIEW);
        return actor.requireOrg();
    }

    /** §J neutral-404 pattern: never reveal that another org's invoice exists. */
    private void requireOwned(UUID organisationId, UUID invoiceId) {
        Invoice invoice = invoiceRepository.findById(invoiceId)
                .orElseThrow(ApiException::notFound);
        if (!organisationId.equals(invoice.getOrganisationId())) {
            throw ApiException.notFound();
        }
    }
}
