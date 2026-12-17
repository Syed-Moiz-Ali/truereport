package com.truereport.billing;

import com.truereport.shared.uuid.UuidV7;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.util.UUID;

/**
 * M3-03: one priced line of an invoice (spec M3-billing §D
 * {@code invoice_lines}, V175). Amounts are AED fils; a line is immutable
 * once written - corrections are new ADJUSTMENT lines, never edits.
 */
@Entity
@Table(name = "invoice_lines")
public class InvoiceLine {

    @Id
    @Column(name = "id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID id;

    @Column(name = "invoice_id", columnDefinition = "BINARY(16)", nullable = false)
    private UUID invoiceId;

    @Column(name = "description", nullable = false, length = 255)
    private String description;

    @Column(name = "quantity", nullable = false)
    private int quantity;

    @Column(name = "unit_amount_minor", nullable = false)
    private long unitAmountMinor;

    @Column(name = "line_total_minor", nullable = false)
    private long lineTotalMinor;

    @Enumerated(EnumType.STRING)
    @Column(name = "kind", nullable = false, length = 16)
    private InvoiceLineKind kind;

    protected InvoiceLine() {
    }

    public InvoiceLine(String description, int quantity, long unitAmountMinor,
                       InvoiceLineKind kind) {
        this.description = description;
        this.quantity = quantity;
        this.unitAmountMinor = unitAmountMinor;
        this.lineTotalMinor = Math.multiplyExact(unitAmountMinor, quantity);
        this.kind = kind;
    }

    @PrePersist
    void ensureId() {
        if (id == null) {
            id = UuidV7.generate();
        }
    }

    void assignInvoice(UUID invoiceId) {
        this.invoiceId = invoiceId;
    }

    public UUID getId() {
        return id;
    }

    public UUID getInvoiceId() {
        return invoiceId;
    }

    public String getDescription() {
        return description;
    }

    public int getQuantity() {
        return quantity;
    }

    public long getUnitAmountMinor() {
        return unitAmountMinor;
    }

    public long getLineTotalMinor() {
        return lineTotalMinor;
    }

    public InvoiceLineKind getKind() {
        return kind;
    }
}
