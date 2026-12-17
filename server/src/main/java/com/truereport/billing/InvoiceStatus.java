package com.truereport.billing;

/**
 * M3-03: invoice lifecycle (spec M3-billing §D/§F, CHECK in V175).
 *
 * <p>DRAFT (generated, no number) - ISSUED (number allocated, due date set) -
 * PAID (cumulative payments cover the total) - VOID (terminal; the number, if
 * any, is kept). Payments only apply to ISSUED invoices; void applies to
 * DRAFT/ISSUED only.
 */
public enum InvoiceStatus {

    DRAFT,
    ISSUED,
    PAID,
    VOID;

    /** PAID and VOID are terminal: no transition leaves them. */
    public boolean isTerminal() {
        return this == PAID || this == VOID;
    }

    /** §D/§F: manual payments are recorded against an issued invoice. */
    public boolean isPayable() {
        return this == ISSUED;
    }

    /** §E: void applies to DRAFT/ISSUED only (a PAID invoice needs a credit note). */
    public boolean isVoidable() {
        return this == DRAFT || this == ISSUED;
    }
}
