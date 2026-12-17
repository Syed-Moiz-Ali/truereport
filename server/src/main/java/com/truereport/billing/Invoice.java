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

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M3-03: manual invoice (spec M3-billing §D {@code invoices}, V175).
 *
 * <p>Money is AED minor units (fils) end to end (decision #2); the buyer and
 * seller names are snapshots so later organisation renames never rewrite an
 * issued document. {@code number} stays NULL until issue allocates it from
 * {@code invoice_sequences} (§F/§G.7) - VOID keeps the number, DRAFT has none.
 * The row is a manual ledger entry designed as future subscription state
 * (decision T6): payments live in {@code payment_records}.
 */
@Entity
@Table(name = "invoices")
public class Invoice extends BaseEntity {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "number", length = 32)
    private String number;

    @Column(name = "organisation_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID organisationId;

    @Column(name = "subscription_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID subscriptionId;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 16)
    private InvoiceStatus status = InvoiceStatus.DRAFT;

    @Column(name = "subtotal_minor", nullable = false)
    private long subtotalMinor;

    @Column(name = "vat_rate_bps", nullable = false)
    private int vatRateBps;

    @Column(name = "vat_minor", nullable = false)
    private long vatMinor;

    @Column(name = "total_minor", nullable = false)
    private long totalMinor;

    @Column(name = "currency", nullable = false, length = 3)
    private String currency = "AED";

    @Column(name = "buyer_name", nullable = false, length = 200)
    private String buyerName;

    @Column(name = "buyer_trn", length = 15)
    private String buyerTrn;

    @Column(name = "seller_name", nullable = false, length = 200)
    private String sellerName;

    @Column(name = "seller_trn", length = 15)
    private String sellerTrn;

    @Column(name = "period_start", nullable = false)
    private LocalDate periodStart;

    @Column(name = "period_end", nullable = false)
    private LocalDate periodEnd;

    @Column(name = "issued_at")
    private LocalDateTime issuedAt;

    @Column(name = "due_at")
    private LocalDateTime dueAt;

    @Column(name = "paid_at")
    private LocalDateTime paidAt;

    @Column(name = "gateway_ref", length = 120)
    private String gatewayRef;

    @Column(name = "created_by", columnDefinition = "BINARY(16)")
    private UUID createdBy;

    @Column(name = "notes", length = 500)
    private String notes;

    @Column(name = "voided_at")
    private LocalDateTime voidedAt;

    @Column(name = "void_reason", length = 255)
    private String voidReason;

    protected Invoice() {
    }

    public Invoice(UUID organisationId, UUID subscriptionId, String buyerName, String sellerName,
                   LocalDate periodStart, LocalDate periodEnd, long subtotalMinor,
                   int vatRateBps, long vatMinor, long totalMinor, String buyerTrn,
                   String sellerTrn, String notes, UUID createdBy) {
        this.organisationId = organisationId;
        this.subscriptionId = subscriptionId;
        this.buyerName = buyerName;
        this.sellerName = sellerName;
        this.periodStart = periodStart;
        this.periodEnd = periodEnd;
        this.subtotalMinor = subtotalMinor;
        this.vatRateBps = vatRateBps;
        this.vatMinor = vatMinor;
        this.totalMinor = totalMinor;
        this.buyerTrn = buyerTrn;
        this.sellerTrn = sellerTrn;
        this.notes = notes;
        this.createdBy = createdBy;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    /** DRAFT -> ISSUED with the allocated number and the payment deadline. */
    public void issue(String number, LocalDateTime issuedAt, LocalDateTime dueAt) {
        if (status != InvoiceStatus.DRAFT) {
            throw new IllegalStateException("Only DRAFT invoices can be issued, was " + status);
        }
        this.number = number;
        this.issuedAt = issuedAt;
        this.dueAt = dueAt;
        this.status = InvoiceStatus.ISSUED;
    }

    /** ISSUED -> PAID when cumulative payments cover the total (§G.9). */
    public void markPaid(LocalDateTime paidAt) {
        if (!status.isPayable()) {
            throw new IllegalStateException("Only ISSUED invoices can be paid, was " + status);
        }
        this.paidAt = paidAt;
        this.status = InvoiceStatus.PAID;
    }

    /** DRAFT/ISSUED -> VOID; the number (when allocated) is kept (§G.7). */
    public void voidInvoice(String reason, LocalDateTime voidedAt) {
        if (!status.isVoidable()) {
            throw new IllegalStateException("Only DRAFT/ISSUED invoices can be voided, was " + status);
        }
        this.voidReason = reason;
        this.voidedAt = voidedAt;
        this.status = InvoiceStatus.VOID;
    }

    public UUID getId() {
        return id;
    }

    public String getNumber() {
        return number;
    }

    public UUID getOrganisationId() {
        return organisationId;
    }

    public UUID getSubscriptionId() {
        return subscriptionId;
    }

    public InvoiceStatus getStatus() {
        return status;
    }

    public long getSubtotalMinor() {
        return subtotalMinor;
    }

    public int getVatRateBps() {
        return vatRateBps;
    }

    public long getVatMinor() {
        return vatMinor;
    }

    public long getTotalMinor() {
        return totalMinor;
    }

    public String getCurrency() {
        return currency;
    }

    public String getBuyerName() {
        return buyerName;
    }

    public String getBuyerTrn() {
        return buyerTrn;
    }

    public String getSellerName() {
        return sellerName;
    }

    public String getSellerTrn() {
        return sellerTrn;
    }

    public LocalDate getPeriodStart() {
        return periodStart;
    }

    public LocalDate getPeriodEnd() {
        return periodEnd;
    }

    public LocalDateTime getIssuedAt() {
        return issuedAt;
    }

    public LocalDateTime getDueAt() {
        return dueAt;
    }

    public LocalDateTime getPaidAt() {
        return paidAt;
    }

    public String getGatewayRef() {
        return gatewayRef;
    }

    public UUID getCreatedBy() {
        return createdBy;
    }

    public String getNotes() {
        return notes;
    }

    public LocalDateTime getVoidedAt() {
        return voidedAt;
    }

    public String getVoidReason() {
        return voidReason;
    }
}
