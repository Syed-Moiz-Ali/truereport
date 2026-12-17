package com.truereport.billing.api;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

/**
 * M3-03 platform billing DTOs (spec M3-billing §F). Minimal by design: the
 * console UI is M3-07, so these cover exactly the manual-invoicing endpoints.
 * Money is AED minor units (fils) everywhere (decision #2).
 */
public final class BillingDtos {

    private BillingDtos() {
    }

    /** §F: generate a DRAFT invoice for an organisation period. */
    public record CreateInvoiceRequest(UUID organisationId, LocalDate periodStart,
                                       LocalDate periodEnd, String notes, String buyerTrn) {
    }

    /** §F/§J: manual payment recording (reference required for manual methods). */
    public record RecordPaymentRequest(Long amountMinor, String method, String reference) {
    }

    /** §E: void carries a reason. */
    public record VoidInvoiceRequest(String reason) {
    }

    public record InvoiceLineDto(UUID id, String description, int quantity,
                                 long unitAmountMinor, long lineTotalMinor, String kind) {
    }

    public record PaymentDto(UUID id, long amountMinor, String method, String reference,
                             UUID recordedBy, LocalDateTime recordedAt) {
    }

    public record InvoiceSummaryDto(UUID id, String number, UUID organisationId,
                                    UUID subscriptionId, String buyerName, String status,
                                    long subtotalMinor, int vatRateBps, long vatMinor,
                                    long totalMinor, String currency, LocalDate periodStart,
                                    LocalDate periodEnd, LocalDateTime issuedAt,
                                    LocalDateTime dueAt, LocalDateTime paidAt,
                                    LocalDateTime createdAt) {
    }

    public record InvoiceDetailDto(InvoiceSummaryDto invoice, String buyerTrn, String sellerName,
                                   String sellerTrn, String gatewayRef, String notes,
                                   LocalDateTime voidedAt, String voidReason, long paidMinor,
                                   long balanceMinor, List<InvoiceLineDto> lines,
                                   List<PaymentDto> payments) {
    }

    public record InvoicePageDto(List<InvoiceSummaryDto> items, long total, int page, int size) {
    }
}
