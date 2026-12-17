package com.truereport.billing;

import com.truereport.shared.persistence.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.util.UUID;

/**
 * M3-01: platform plan catalogue (spec M3-billing §D {@code plans}).
 *
 * <p>Money is AED minor units (fils) excluding VAT; {@code vatRateBps} 500 is
 * the 5% UAE VAT. Rows are seeded by V174 with the PROPOSED tiers
 * (founder-confirmable, Q75) and are edited through the platform billing
 * console in M3-07 - no code creates plans in M3-01.
 */
@Entity
@Table(name = "plans")
public class Plan extends BaseEntity {

    /** Entry tier: every organisation starts its trial on it (§G.4). */
    public static final String STARTER_CODE = "STARTER";

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "code", nullable = false, length = 32)
    private String code;

    @Column(name = "name", nullable = false, length = 120)
    private String name;

    @Column(name = "price_minor", nullable = false)
    private long priceMinor;

    @Column(name = "currency", nullable = false, length = 3)
    private String currency = "AED";

    @Column(name = "vat_rate_bps", nullable = false)
    private int vatRateBps = 500;

    @Column(name = "included_seats", nullable = false)
    private int includedSeats;

    @Column(name = "included_branches", nullable = false)
    private int includedBranches;

    @Column(name = "included_jobs_monthly", nullable = false)
    private int includedJobsMonthly;

    @Column(name = "storage_soft_bytes", nullable = false)
    private long storageSoftBytes;

    @Column(name = "deliveries_soft_monthly", nullable = false)
    private int deliveriesSoftMonthly;

    @Column(name = "active", nullable = false)
    private boolean active = true;

    @Column(name = "sort_order", nullable = false)
    private int sortOrder;

    protected Plan() {
    }

    public UUID getId() {
        return id;
    }

    public String getCode() {
        return code;
    }

    public String getName() {
        return name;
    }

    public long getPriceMinor() {
        return priceMinor;
    }

    public String getCurrency() {
        return currency;
    }

    public int getVatRateBps() {
        return vatRateBps;
    }

    public int getIncludedSeats() {
        return includedSeats;
    }

    public int getIncludedBranches() {
        return includedBranches;
    }

    public int getIncludedJobsMonthly() {
        return includedJobsMonthly;
    }

    public long getStorageSoftBytes() {
        return storageSoftBytes;
    }

    public int getDeliveriesSoftMonthly() {
        return deliveriesSoftMonthly;
    }

    public boolean isActive() {
        return active;
    }

    public int getSortOrder() {
        return sortOrder;
    }
}
