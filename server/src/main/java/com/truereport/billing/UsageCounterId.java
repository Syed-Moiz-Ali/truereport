package com.truereport.billing;

import java.io.Serializable;
import java.time.LocalDate;
import java.util.Objects;
import java.util.UUID;

/**
 * M3-02: composite key of {@code usage_counters} (spec M3-billing §D):
 * one row per organisation per period.
 */
public class UsageCounterId implements Serializable {

    private UUID organisationId;
    private LocalDate periodStart;

    public UsageCounterId() {
    }

    public UsageCounterId(UUID organisationId, LocalDate periodStart) {
        this.organisationId = organisationId;
        this.periodStart = periodStart;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public LocalDate getPeriodStart() {
        return periodStart;
    }

    @Override
    public boolean equals(Object other) {
        if (this == other) {
            return true;
        }
        if (!(other instanceof UsageCounterId that)) {
            return false;
        }
        return Objects.equals(organisationId, that.organisationId)
                && Objects.equals(periodStart, that.periodStart);
    }

    @Override
    public int hashCode() {
        return Objects.hash(organisationId, periodStart);
    }
}
