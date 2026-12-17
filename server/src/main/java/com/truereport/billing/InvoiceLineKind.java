package com.truereport.billing;

/**
 * M3-03: invoice line kinds (spec M3-billing §D, CHECK in V175).
 *
 * <p>PLAN is the subscription price for the period, OVERAGE is the priced
 * usage beyond the plan allowance (jobs, §D/FIXES-2), ADJUSTMENT is reserved
 * for console corrections/credit notes (M3-07) - no code path creates one yet.
 */
public enum InvoiceLineKind {

    PLAN,
    OVERAGE,
    ADJUSTMENT
}
