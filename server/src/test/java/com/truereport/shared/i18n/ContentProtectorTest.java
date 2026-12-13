package com.truereport.shared.i18n;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (i18n): ContentProtector — every default pattern family
 * (placeholders, printf/dollar refs, URLs, emails, VINs, comparators,
 * measurements, ranges, codes), custom pattern handling incl. broken
 * regex tolerance, locked glossary terms (case-sensitive and not),
 * restore round-trips, and lost-token failures including the
 * altered-wrapper diagnostic.
 */
class ContentProtectorTest {

    private final ContentProtector protector = new ContentProtector();

    private String roundTrip(String text) {
        ContentProtector.Protection protection = protector.protect(text, null, List.of());
        return protector.restore(protection.text(), protection);
    }

    @Test
    void protectsEndsOfEveryDefaultPatternFamily() {
        String text = "Show {count} of %s and $1 at https://x.test/a?b=1 or mail a@b.test "
                + "VIN 9BWZZZ377VT123456 temp >50C depth 10 mm range 10-20 code AB-1234 rev 1234-AB end";
        ContentProtector.Protection protection = protector.protect(text, null, List.of());
        String protectedText = protection.text();
        for (String fragment : List.of("{count}", "%s", "$1", "https://x.test/a?b=1",
                "a@b.test", "9BWZZZ377VT123456", ">", "10 mm", "10-20", "AB-1234", "1234-AB")) {
            assertFalse(protectedText.contains(fragment), "protected away: " + fragment);
            assertTrue(protection.replacements().containsValue(fragment),
                    "replacement recorded for: " + fragment);
        }
        for (String token : protection.replacements().keySet()) {
            assertTrue(token.startsWith("QZ") && token.endsWith("QZ"), token);
            assertTrue(protectedText.contains(token), token);
        }
        assertEquals(text, protector.restore(protectedText, protection));
    }

    @Test
    void plainTextPassesThroughUnchanged() {
        ContentProtector.Protection protection = protector.protect("Brake pedal worn", null, null);
        assertEquals("Brake pedal worn", protection.text());
        assertTrue(protection.replacements().isEmpty());
        assertEquals("", protector.protect(null, null, null).text());
        assertEquals("", protector.restore(null, protection));
    }

    @Test
    void tokensAreUniqueWithinAProtection() {
        ContentProtector.Protection protection = protector.protect(
                "{a} {b} {a} 10 mm 20 mm", null, List.of());
        Set<String> tokens = protection.replacements().keySet();
        assertEquals(protection.replacements().size(), tokens.size());
        assertEquals(5, tokens.size(), "every occurrence gets its own token");
        assertEquals(5, tokens.stream().collect(Collectors.toSet()).size());
    }

    @Test
    void lockedTermsAreReplacedCaseInsensitivelyUnlessSensitive() {
        ContentProtector.GlossaryTerm loose =
                new ContentProtector.GlossaryTerm("Brake", "Frénos", false, true);
        ContentProtector.Protection protection = protector.protect(
                "brake and BRAKE pedal", null, List.of(loose));
        assertFalse(protection.text().toLowerCase().contains("brake"), protection.text());
        assertEquals("Frénos and Frénos pedal", protector.restore(protection.text(), protection));

        ContentProtector.GlossaryTerm strict =
                new ContentProtector.GlossaryTerm("Brake", "Frénos", true, true);
        ContentProtector.Protection strictProtection = protector.protect(
                "brake and Brake pedal", null, List.of(strict));
        assertTrue(strictProtection.text().contains("brake"), "lowercase survives strict term");
        assertFalse(strictProtection.text().contains("Brake"), "exact-case replaced");
        assertEquals("brake and Frénos pedal",
                protector.restore(strictProtection.text(), strictProtection));
    }

    @Test
    void blankLockedTermsAreSkipped() {
        ContentProtector.Protection protection = protector.protect("hello world", null,
                List.of(new ContentProtector.GlossaryTerm(" ", "x", false, true),
                        new ContentProtector.GlossaryTerm(null, "x", false, true)));
        assertEquals("hello world", protection.text());
        assertTrue(protection.replacements().isEmpty());
    }

    @Test
    void customPatternsApplyAndBrokenOnesAreIgnored() {
        ContentProtector.Protection protection = protector.protect(
                "a Zorble here", "Zorble;[broken(\n\\s+", List.of());
        assertFalse(protection.text().contains("Zorble"), protection.text());
        assertEquals("a Zorble here", protector.restore(protection.text(), protection));

        ContentProtector.Protection none = protector.protect("a Zorble here", "  ", List.of());
        assertEquals("a Zorble here", none.text(), "blank pattern string adds no patterns");
        ContentProtector.Protection nullPatterns = protector.protect("a Zorble here", null, List.of());
        assertEquals("a Zorble here", nullPatterns.text());
    }

    @Test
    void lostTokenFailsLoudlyWithWrapperDiagnostic() {
        ContentProtector.Protection protection = protector.protect("value {count} here", null, List.of());
        String token = protection.replacements().keySet().iterator().next();
        String digits = token.replaceAll("[^0-9]", "");

        ContentProtector.PlaceholderLostException dropped = assertThrows(
                ContentProtector.PlaceholderLostException.class,
                () -> protector.restore("value missing here", protection));
        assertTrue(dropped.getMessage().startsWith(ContentProtector.PLACEHOLDER_LOST),
                dropped.getMessage());
        assertTrue(dropped.getMessage().contains(token), dropped.getMessage());

        String mangled = protection.text().replace(token, "XX" + digits + "XX");
        ContentProtector.PlaceholderLostException altered = assertThrows(
                ContentProtector.PlaceholderLostException.class,
                () -> protector.restore(mangled, protection));
        assertTrue(altered.getMessage().contains("(wrapper altered)"), altered.getMessage());
    }

    @Test
    void tokensFromAnotherProtectionDoNotRestore() {
        ContentProtector.Protection first = protector.protect("a {x}", null, List.of());
        ContentProtector.Protection second = protector.protect("b {y}", null, List.of());
        assertFalse(first.replacements().keySet().equals(second.replacements().keySet()));
        assertThrows(ContentProtector.PlaceholderLostException.class,
                () -> protector.restore(second.text(), first));
        assertEquals("a {x}", roundTrip("a {x}"));
    }
}
