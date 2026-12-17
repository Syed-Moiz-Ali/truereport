package com.truereport.tenancy;

import java.util.Locale;

/**
 * M4-02: WCAG 2.x relative-luminance contrast math for organisation brand
 * colours (M4-white-label §E). The formula mirrors the CI-side gate
 * ({@code tools/ci/contrast_gate.py}) so a colour accepted by the server is
 * judged by exactly the same numbers as the client theme audit.
 *
 * <p>Colours are {@code #RRGGBB} (the {@code CHAR(7)} storage shape). The
 * ratio is symmetric and always in {@code [1, 21]}.
 */
public final class BrandContrast {

    private BrandContrast() {
    }

    /** WCAG contrast ratio between two {@code #RRGGBB} colours. */
    public static double ratio(String first, String second) {
        double a = luminance(first);
        double b = luminance(second);
        return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
    }

    /** WCAG relative luminance of a {@code #RRGGBB} colour. */
    public static double luminance(String hex) {
        String value = normalise(hex).substring(1);
        double red = channel(Integer.parseInt(value.substring(0, 2), 16));
        double green = channel(Integer.parseInt(value.substring(2, 4), 16));
        double blue = channel(Integer.parseInt(value.substring(4, 6), 16));
        return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
    }

    /** Uppercase {@code #RRGGBB}, or {@link IllegalArgumentException} when malformed. */
    public static String normalise(String hex) {
        String value = hex == null ? "" : hex.trim();
        if (value.startsWith("#")) {
            value = value.substring(1);
        }
        if (!value.matches("[0-9A-Fa-f]{6}")) {
            throw new IllegalArgumentException("Not a #RRGGBB colour: " + hex);
        }
        return "#" + value.toUpperCase(Locale.ROOT);
    }

    private static double channel(int value) {
        double channel = value / 255.0;
        return channel <= 0.03928
                ? channel / 12.92
                : Math.pow((channel + 0.055) / 1.055, 2.4);
    }
}
