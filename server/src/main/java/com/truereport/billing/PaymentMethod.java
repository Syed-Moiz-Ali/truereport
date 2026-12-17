package com.truereport.billing;

/**
 * M3-03: manual payment methods (spec M3-billing §D, CHECK in V175).
 *
 * <p>CARD_GATEWAY is the reserved gateway seam (decision T6, M3-08/M5-08):
 * the manual provider never creates it, but the ledger and API accept the
 * value so the future gateway card needs no schema change.
 */
public enum PaymentMethod {

    MANUAL_TRANSFER,
    CASH,
    CARD_GATEWAY
}
