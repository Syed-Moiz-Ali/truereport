package com.truereport.tenancy;

import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * M4-05: the brand a public artefact (PDF, public report page, delivery
 * email) renders with (M4-white-label §C/§E/§G).
 *
 * <p>Every field is already resolved: a null stored value fell back to the
 * platform default before this record was built, so consumers never need the
 * fallback table. Unbranded organisations therefore render exactly the
 * TrueReport look (§G.2): the template model exposes {@code branded=false}
 * and empty CSS overrides, and the templates keep their original literals.
 *
 * <p>The logo bytes are optional. They are embedded into PDFs as a data URI
 * (Chromium prints from a temporary file and cannot fetch a relative URL) and
 * served to browsers through the public logo endpoint (Q81 default:
 * public-read key, one-day cache).
 */
public record BrandProfile(String name, String primaryColor, String accentColor,
                           String supportEmail, String slug, byte[] logoBytes,
                           String logoMime) {

    /** Public logo path; the slug query keeps it independent of the M4-04 subdomain. */
    public static final String LOGO_PATH = "/api/v1/public/branding/logo";

    private static final String TRADEMARK_WORDMARK = "TrueReport\u2122";
    private static final Pattern HEX_COLOR = Pattern.compile("^#[0-9A-Fa-f]{6}$");

    public static BrandProfile platformDefault() {
        return new BrandProfile(OrgBrandingService.DEFAULT_BRAND_NAME,
                OrgBrandingService.DEFAULT_PRIMARY_COLOR,
                OrgBrandingService.DEFAULT_ACCENT_COLOR, null, null, null, null);
    }

    public boolean hasLogo() {
        return logoBytes != null && logoBytes.length > 0 && logoMime != null;
    }

    /** True when the profile differs from the platform default look. */
    public boolean branded() {
        return !OrgBrandingService.DEFAULT_BRAND_NAME.equals(name)
                || !OrgBrandingService.DEFAULT_PRIMARY_COLOR.equals(primaryColor)
                || !OrgBrandingService.DEFAULT_ACCENT_COLOR.equals(accentColor)
                || hasLogo();
    }

    /** Public logo URL, present only when a logo exists. */
    public String logoUrl() {
        return hasLogo() && slug != null && !slug.isBlank()
                ? LOGO_PATH + "?slug=" + slug : null;
    }

    public String logoDataUri() {
        return hasLogo() ? "data:" + logoMime + ";base64,"
                + Base64.getEncoder().encodeToString(logoBytes) : null;
    }

    /**
     * Variables shared by every branded template. Values are always
     * non-null; empty CSS strings mean "keep the template's own defaults".
     */
    public Map<String, Object> templateModel() {
        boolean branded = branded();
        Map<String, Object> model = new LinkedHashMap<>();
        model.put("name", name);
        // The print wordmark keeps the trademark sign only for the platform brand.
        model.put("headerName", branded ? name : TRADEMARK_WORDMARK);
        model.put("primary", primaryColor);
        model.put("accent", accentColor);
        model.put("branded", branded);
        model.put("hasLogo", hasLogo());
        model.put("logoUrl", logoUrl());
        model.put("logoDataUri", logoDataUri());
        model.put("printCss", branded ? printCss() : "");
        model.put("pageCss", branded ? pageCss() : "");
        return model;
    }

    /**
     * Print stylesheet overrides for {@code report/print-report.html}. Only the
     * print-safe uses are re-coloured: the primary colour keeps the ≥4.5:1
     * white-text guarantee for headings and header bands, the accent keeps the
     * ≥3:1 non-text guarantee for rules and dots. Generated server-side because
     * the {@code @page} margin-box content cannot read Thymeleaf variables.
     */
    public String printCss() {
        String soft = tint(primaryColor, 0.9);
        return String.join("\n",
                ":root { --brand: " + accentColor + "; --brand-dark: " + primaryColor
                        + "; --brand-bg: " + soft + "; }",
                ".cover-page { background: linear-gradient(155deg, #0A2F22 0%, "
                        + primaryColor + " 100%); }",
                ".cover-brand-icon svg { stroke: " + accentColor + "; }",
                ".cover-pill-brand { background: " + primaryColor
                        + "; border-color: " + primaryColor + "; }",
                ".exec-summary-bar { background: linear-gradient(135deg, #0A2F22, "
                        + primaryColor + "); }",
                "@page { @bottom-left { content: " + cssString(name)
                        + "; font: 7pt sans-serif; color: " + primaryColor + "; } }");
    }

    /**
     * Theme overrides for the public report page. Dark-mode blocks in
     * {@code report.css} are more specific than {@code :root}, so they keep
     * their readable mint palette and only the light theme takes the brand.
     */
    public String pageCss() {
        String soft = tint(primaryColor, 0.9);
        return ":root { --accent: " + primaryColor + "; --on-accent: #FFFFFF;"
                + " --accent-soft: " + soft + "; }";
    }

    /** {@code #RRGGBB} normalised to upper case, or the fallback when missing/invalid. */
    public static String color(String value, String fallback) {
        if (value == null || !HEX_COLOR.matcher(value.trim()).matches()) {
            return fallback;
        }
        return value.trim().toUpperCase(Locale.ROOT);
    }

    /** Trims a stored name; null/blank inherits the platform default. */
    public static String name(String value) {
        if (value == null || value.isBlank()) {
            return OrgBrandingService.DEFAULT_BRAND_NAME;
        }
        return value.trim();
    }

    private static String tint(String hex, double whiteShare) {
        int value = Integer.parseInt(hex.substring(1), 16);
        int red = (value >> 16) & 0xFF;
        int green = (value >> 8) & 0xFF;
        int blue = value & 0xFF;
        return String.format("#%02X%02X%02X",
                Math.round(red + (255 - red) * whiteShare),
                Math.round(green + (255 - green) * whiteShare),
                Math.round(blue + (255 - blue) * whiteShare));
    }

    /**
     * A CSS string literal that cannot break out of the {@code <style>} block
     * it is inlined into (the brand name is tenant-controlled): quotes and
     * backslashes are escaped, {@code <} becomes a CSS escape and line breaks
     * collapse.
     */
    static String cssString(String value) {
        StringBuilder out = new StringBuilder("\"");
        for (char character : value.toCharArray()) {
            switch (character) {
                case '\\' -> out.append("\\\\");
                case '"' -> out.append("\\\"");
                case '<' -> out.append("\\3C ");
                case '\n', '\r' -> out.append(' ');
                default -> out.append(character);
            }
        }
        return out.append('"').toString();
    }
}
