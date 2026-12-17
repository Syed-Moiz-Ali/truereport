package com.truereport.billing;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.Locale;

/**
 * M3-03: per-calendar-year invoice numbers, INV-YYYY-NNNNNN (spec M3-billing
 * §D {@code invoice_sequences}, §G.7 - sequential per year, no reuse on VOID).
 *
 * <p>The allocation is one transaction with the issue: the sequence row is
 * locked with {@code SELECT ... FOR UPDATE} before it is read and bumped, so
 * two concurrent issues can never share a number. The unique index on
 * {@code invoices.number} is the final arbiter. The {@code INSERT .. ON
 * DUPLICATE KEY} makes the first allocation of a year race-safe too.
 */
@Component
public class InvoiceNumberAllocator {

    private final JdbcTemplate jdbc;

    public InvoiceNumberAllocator(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Allocates the next number for the year; must run inside the issue tx. */
    @Transactional
    public String allocate(int year) {
        jdbc.update("INSERT INTO invoice_sequences (year, last_number) VALUES (?, 0)"
                + " ON DUPLICATE KEY UPDATE last_number = last_number", year);
        Integer last = jdbc.queryForObject(
                "SELECT last_number FROM invoice_sequences WHERE year = ? FOR UPDATE",
                Integer.class, year);
        int next = (last == null ? 0 : last) + 1;
        jdbc.update("UPDATE invoice_sequences SET last_number = ? WHERE year = ?", next, year);
        return String.format(Locale.ROOT, "INV-%d-%06d", year, next);
    }
}
