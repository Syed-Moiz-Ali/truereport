package com.truereport.billing;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * M7-05: the anonymous pricing-page read of the plan catalogue
 * (M7-go-to-market §E/§F). Only ACTIVE plans are exposed, in the catalogue's
 * own sort order, and only presentation fields - never ids, feature switches
 * or internal storage keys. The marketing site renders whatever this returns,
 * so a price edited in the platform billing console changes the pricing page
 * with no deploy (§G.6: prices are never hard-coded in the site).
 *
 * <p>Money stays exact: {@code priceAed} is {@link Money#format(long)} of the
 * stored minor units (excluding VAT) and {@code vatPercent} is
 * {@link Money#percent(int)} of the stored basis points, so the page can label
 * the VAT honestly instead of assuming 5%.
 */
@Service
public class PublicPlansService {

    private static final long GIB = 1024L * 1024L * 1024L;

    private final PlanRepository plans;

    public PublicPlansService(PlanRepository plans) {
        this.plans = plans;
    }

    @Transactional(readOnly = true)
    public List<PublicPlanDto> activePlans() {
        return plans.findByActiveTrueOrderBySortOrderAsc().stream()
                .map(PublicPlansService::toDto)
                .toList();
    }

    /**
     * Display allowances for one tier. All values are summaries of the stored
     * caps; enforcement always reads the entity, never this DTO.
     */
    public record LimitsDto(int seats, int branches, int jobsMonthly,
                            long storageGb, int deliveriesMonthly) {
    }

    /**
     * One pricing card. {@code priceAed} excludes VAT (the invoice adds it);
     * {@code vatPercent} is the display form of the stored rate.
     */
    public record PublicPlanDto(String code, String name, String priceAed, String currency,
                                String vatPercent, LimitsDto limits) {
    }

    static PublicPlanDto toDto(Plan plan) {
        return new PublicPlanDto(
                plan.getCode(),
                plan.getName(),
                Money.format(plan.getPriceMinor()),
                plan.getCurrency(),
                Money.percent(plan.getVatRateBps()),
                new LimitsDto(
                        plan.getIncludedSeats(),
                        plan.getIncludedBranches(),
                        plan.getIncludedJobsMonthly(),
                        // Display summary only: the seeded caps are whole GiB.
                        plan.getStorageSoftBytes() / GIB,
                        plan.getDeliveriesSoftMonthly()));
    }
}
