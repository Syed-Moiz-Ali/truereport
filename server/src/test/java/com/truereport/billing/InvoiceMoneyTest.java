package com.truereport.billing;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * M3-03: VAT rounding edges in fils (§E: {@code vat = round(subtotal * bps /
 * 10000)}, HALF_UP). The spec fixture 14900 fils -> 745 is pinned here.
 */
class InvoiceMoneyTest {

    @Test
    void vatRoundsHalfUpInMinorUnits() {
        // Exact 5% values.
        assertEquals(745, Money.vat(14900, 500), "AED 149.00 -> VAT 7.45");
        assertEquals(2245, Money.vat(44900, 500));
        assertEquals(7495, Money.vat(149900, 500));
        // 0.5 fil rounds up (HALF_UP), anything below rounds down.
        assertEquals(1, Money.vat(10, 500), "0.5 fil rounds half up");
        assertEquals(0, Money.vat(9, 500), "0.45 fil rounds down");
        assertEquals(0, Money.vat(1, 500), "0.05 fil rounds down");
        assertEquals(0, Money.vat(0, 500));
    }

    @Test
    void vatHandlesOtherRatesAndNegativesAwayFromZero() {
        assertEquals(1000, Money.vat(10000, 1000), "10% of AED 100.00");
        assertEquals(0, Money.vat(10000, 0), "0 bps is no VAT");
        // ADJUSTMENT lines may be negative; HALF_UP rounds away from zero.
        assertEquals(-745, Money.vat(-14900, 500));
        assertEquals(-1, Money.vat(-10, 500));
    }

    @Test
    void formatAndPercentAreDisplayOnly() {
        assertEquals("149.00", Money.format(14900));
        assertEquals("0.05", Money.format(5));
        assertEquals("-1.50", Money.format(-150));
        assertEquals("5", Money.percent(500));
        assertEquals("2.5", Money.percent(250));
    }
}
