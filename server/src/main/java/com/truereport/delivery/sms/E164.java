package com.truereport.delivery.sms;

import java.util.regex.Pattern;

/**
 * M5-05: E.164 normalisation for SMS recipients (M5-enterprise §E).
 *
 * <p>A phone number is sent to a vendor in exactly one shape: {@code +} then
 * 8-15 digits with a non-zero country code. Stored customer phones are free
 * text, so {@link #normalize(String)} strips formatting, accepts a leading
 * {@code 00} international prefix and an omitted {@code +}, and returns an
 * empty string for anything that cannot be a full international number.
 * National-format numbers ({@code 0501234567}) are deliberately NOT guessed:
 * the country code is unknowable, and inventing one could text a stranger.
 */
public final class E164 {

    private static final Pattern CANONICAL = Pattern.compile("\\+[1-9]\\d{7,14}");

    private E164() {
    }

    /** Canonical {@code +<digits>} form, or {@code ""} when the input is not E.164. */
    public static String normalize(String raw) {
        if (raw == null || raw.isBlank()) {
            return "";
        }
        String digits = raw.trim().replaceAll("[^0-9+]", "");
        if (digits.startsWith("00")) {
            digits = "+" + digits.substring(2);
        } else if (!digits.startsWith("+")) {
            digits = "+" + digits;
        }
        return CANONICAL.matcher(digits).matches() ? digits : "";
    }

    /** Last four digits for logs and errors - never the full number. */
    public static String masked(String raw) {
        String canonical = normalize(raw);
        String digits = canonical.isEmpty()
                ? (raw == null ? "" : raw.replaceAll("[^0-9]", "")) : canonical;
        if (digits.length() <= 4) {
            return "***";
        }
        return "***" + digits.substring(digits.length() - 4);
    }
}
