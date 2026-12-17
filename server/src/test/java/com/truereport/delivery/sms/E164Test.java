package com.truereport.delivery.sms;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * M5-05: E.164 normalisation - accepted international shapes and the
 * deliberate rejection of national-format or impossible numbers.
 */
class E164Test {

    @Test
    void acceptsInternationalShapesWithFormatting() {
        assertEquals("+971500000001", E164.normalize("+971500000001"));
        assertEquals("+971500000001", E164.normalize("+971 50 000 0001"));
        assertEquals("+971500000001", E164.normalize("971500000001"));
        assertEquals("+971500000001", E164.normalize("00971500000001"));
        assertEquals("+14155552671", E164.normalize("+1 (415) 555-2671"));
        assertEquals("+971500000001", E164.normalize("  +971-500-000-001  "));
    }

    @Test
    void rejectsAnythingThatIsNotAFullInternationalNumber() {
        String[] invalid = {
                null, "", "   ", "abc", "+123", "123",
                "0501234567", "+0501234567", "0123456789",
                "+1234567890123456", "++971500000001", "+971-abc",
        };
        for (String raw : invalid) {
            assertEquals("", E164.normalize(raw), "accepted: " + raw);
        }
    }

    @Test
    void masksToTheLastFourDigits() {
        assertEquals("***0001", E164.masked("+971500000001"));
        assertEquals("***9999", E164.masked("+971599999999"));
        assertEquals("***", E164.masked("12"));
        assertEquals("***", E164.masked(null));
    }
}
