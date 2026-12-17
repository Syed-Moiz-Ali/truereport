package com.truereport.tenancy;

import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M4-05: the resolved brand model. Unbranded organisations must expose the
 * platform defaults with empty CSS overrides (the templates then keep their
 * original literals, §G.2); branded ones inject their values everywhere a
 * public artefact renders, and tenant-controlled text can never break out of
 * the generated style block.
 */
class BrandProfileTest {

    private static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G'};

    private static BrandProfile branded(String name) {
        return new BrandProfile(name, "#123456", "#654321", "help@acme.test", "acme",
                PNG, "image/png");
    }

    @Test
    void platformDefaultIsTheUnbrandedTrueReportLook() {
        BrandProfile defaults = BrandProfile.platformDefault();
        assertEquals("TrueReport", defaults.name());
        assertEquals("#006C49", defaults.primaryColor());
        assertEquals("#006C49", defaults.accentColor());
        assertFalse(defaults.branded());
        assertFalse(defaults.hasLogo());
        assertNull(defaults.logoUrl());
        assertNull(defaults.logoDataUri());

        Map<String, Object> model = defaults.templateModel();
        assertEquals("TrueReport", model.get("name"));
        assertEquals("TrueReport\u2122", model.get("headerName"));
        assertEquals("#006C49", model.get("primary"));
        assertEquals(false, model.get("branded"));
        assertEquals("", model.get("printCss"), "no override: the template literals stand");
        assertEquals("", model.get("pageCss"));
    }

    @Test
    void brandedProfileInjectsItsValuesIntoEveryTemplate() {
        BrandProfile brand = branded("Acme Inspections");
        assertTrue(brand.branded());
        assertTrue(brand.hasLogo());
        assertEquals("/api/v1/public/branding/logo?slug=acme", brand.logoUrl());
        assertTrue(brand.logoDataUri().startsWith("data:image/png;base64,"));

        Map<String, Object> model = brand.templateModel();
        assertEquals("Acme Inspections", model.get("name"));
        assertEquals("Acme Inspections", model.get("headerName"));
        assertEquals("#123456", model.get("primary"));
        assertEquals("#654321", model.get("accent"));

        String printCss = (String) model.get("printCss");
        assertTrue(printCss.contains("--brand-dark: #123456"), printCss);
        assertTrue(printCss.contains("--brand: #654321"), printCss);
        assertTrue(printCss.contains("content: \"Acme Inspections\""), printCss);
        assertTrue(printCss.contains("@page"), printCss);

        String pageCss = (String) model.get("pageCss");
        assertTrue(pageCss.contains("--accent: #123456"), pageCss);
        assertTrue(pageCss.contains("--on-accent: #FFFFFF"), pageCss);
    }

    @Test
    void aBrandWithoutLogoHasNoLogoUrlOrDataUri() {
        BrandProfile brand = new BrandProfile("Acme", "#123456", "#654321", null, "acme",
                null, null);
        assertFalse(brand.hasLogo());
        assertNull(brand.logoUrl());
        assertNull(brand.logoDataUri());
    }

    @Test
    void supportEmailAloneDoesNotCountAsABrandedLook() {
        BrandProfile brand = new BrandProfile("TrueReport", "#006C49", "#006C49",
                "help@truereport.test", "tr", null, null);
        assertFalse(brand.branded());
    }

    @Test
    void tenantControlledNameCannotBreakOutOfTheStyleBlock() {
        String hostile = "Acme \"Elite\" </style><script>alert(1)</script>\n{color:red}";
        String css = branded(hostile).printCss();
        assertFalse(css.contains("</style>"), css);
        assertFalse(css.contains("<script>"), css);
        assertTrue(css.contains("\\\"Elite\\\""), css);
        assertTrue(css.contains("\\3C "), css);
        assertFalse(css.contains("\n{color:red}"), "line breaks collapse inside the literal");
    }

    @Test
    void coloursAndNamesAreNormalisedWithSafeFallbacks() {
        assertEquals("#006C49", BrandProfile.color(null, "#006C49"));
        assertEquals("#006C49", BrandProfile.color("#12345", "#006C49"));
        assertEquals("#006C49", BrandProfile.color("red", "#006C49"));
        assertEquals("#00FF6C", BrandProfile.color(" #00ff6c ", "#006C49"));
        assertEquals("TrueReport", BrandProfile.name(null));
        assertEquals("TrueReport", BrandProfile.name("  "));
        assertEquals("Acme", BrandProfile.name("  Acme "));
    }

    @Test
    void softTintDerivesFromThePrimaryColour() {
        String printCss = branded("Acme").printCss();
        // #123456 at 10% over white.
        assertTrue(printCss.contains("--brand-bg: #E7EBEE"), printCss);
    }

    @Test
    void logoMimeTravelsWithTheBytes() {
        BrandProfile brand = new BrandProfile("Acme", "#123456", "#654321", null, "acme",
                "jpeg".getBytes(StandardCharsets.UTF_8), "image/jpeg");
        assertTrue(brand.logoDataUri().startsWith("data:image/jpeg;base64,"));
        assertFalse(new BrandProfile("Acme", "#123456", "#654321", null, "acme",
                PNG, null).hasLogo(), "bytes without a mime are not servable");
    }
}
