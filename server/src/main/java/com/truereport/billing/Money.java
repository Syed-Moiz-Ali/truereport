package com.truereport.billing;

import java.math.BigDecimal;
import java.math.RoundingMode;

/**
 * M3-03: AED money math in minor units (fils) - the single rounding rule
 * (spec M3-billing §E: {@code vat = round(subtotal * bps / 10000)}).
 *
 * <p>VAT is rounded HALF-UP (away from zero) on the exact decimal value, so a
 * 5% VAT on AED 149.00 (14900 fils) is exactly 745 fils and a half-fil (e.g.
 * 10 fils at 5% = 0.5 fils) rounds to 1 fil. All arithmetic is exact
 * {@link BigDecimal} - never binary floating point.
 */
public final class Money {

    public static final String AED = "AED";

    private static final BigDecimal BPS = BigDecimal.valueOf(10_000);

    private Money() {
    }

    /** 5% VAT in basis points (decision #2: UAE AED + 5% VAT). */
    public static long vat(long subtotalMinor, int vatRateBps) {
        return BigDecimal.valueOf(subtotalMinor)
                .multiply(BigDecimal.valueOf(vatRateBps))
                .divide(BPS)
                .setScale(0, RoundingMode.HALF_UP)
                .longValueExact();
    }

    /** 14900 -> "149.00" (two decimals, no currency symbol - templates add AED). */
    public static String format(long minor) {
        return BigDecimal.valueOf(minor, 2).toPlainString();
    }

    /** 500 bps -> "5"; 250 -> "2.5" (display only). */
    public static String percent(int bps) {
        return BigDecimal.valueOf(bps, 2).stripTrailingZeros().toPlainString();
    }
}
