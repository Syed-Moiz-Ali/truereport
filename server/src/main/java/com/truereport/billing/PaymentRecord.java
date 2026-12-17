package com.truereport.billing;

import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * M3-03: append-only manual payment ledger row (spec M3-billing §D
 * {@code payment_records}, V175; decision T6 - the ledger is designed as
 * future subscription state). Amounts are AED fils; rows are never mutated or
 * deleted - an overpayment is credited in the subscription event, not refunded
 * (§G.9, no refund flow v1).
 */
@Entity
@Table(name = "payment_records")
public class PaymentRecord {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "invoice_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID invoiceId;

    @Column(name = "amount_minor", nullable = false)
    private long amountMinor;

    @Enumerated(EnumType.STRING)
    @Column(name = "method", nullable = false, length = 24)
    private PaymentMethod method;

    @Column(name = "reference", length = 120)
    private String reference;

    @Column(name = "recorded_by", columnDefinition = "BINARY(16)")
    private UUID recordedBy;

    @Column(name = "recorded_at", nullable = false)
    private LocalDateTime recordedAt;

    protected PaymentRecord() {
    }

    public PaymentRecord(UUID invoiceId, long amountMinor, PaymentMethod method,
                         String reference, UUID recordedBy, LocalDateTime recordedAt) {
        this.invoiceId = invoiceId;
        this.amountMinor = amountMinor;
        this.method = method;
        this.reference = reference;
        this.recordedBy = recordedBy;
        this.recordedAt = recordedAt;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    public UUID getId() {
        return id;
    }

    public UUID getInvoiceId() {
        return invoiceId;
    }

    public long getAmountMinor() {
        return amountMinor;
    }

    public PaymentMethod getMethod() {
        return method;
    }

    public String getReference() {
        return reference;
    }

    public UUID getRecordedBy() {
        return recordedBy;
    }

    public LocalDateTime getRecordedAt() {
        return recordedAt;
    }
}
