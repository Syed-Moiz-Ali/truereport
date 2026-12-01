package com.truereport.shared.time;

import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeParseException;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QA-A1: the UTC-instant contract. An offset value is a real instant;
 * a naive value is a Dubai wall time; every emission carries {@code Z}.
 */
class InstantTimesTest {

    @Test
    void offsetInstantConvertsToUtc() {
        assertEquals(LocalDateTime.of(2026, 12, 15, 10, 0, 0),
                InstantTimes.parseStoredUtc("2026-12-15T10:00:00Z"));
        assertEquals(LocalDateTime.of(2026, 12, 15, 6, 0, 0),
                InstantTimes.parseStoredUtc("2026-12-15T10:00:00+04:00"));
    }

    @Test
    void naiveValueAssumesDubaiWall() {
        assertEquals(LocalDateTime.of(2026, 12, 15, 10, 0, 0),
                InstantTimes.parseStoredUtc("2026-12-15T14:00:00"));
    }

    @Test
    void blankAndGarbage() {
        assertNull(InstantTimes.parseStoredUtc(null));
        assertNull(InstantTimes.parseStoredUtc("  "));
        assertThrows(DateTimeParseException.class,
                () -> InstantTimes.parseStoredUtc("not-a-date"));
    }

    @Test
    void formatEmitsZulu() {
        assertEquals("2026-12-15T10:00:00Z",
                InstantTimes.formatUtc(LocalDateTime.of(2026, 12, 15, 10, 0, 0)));
        assertNull(InstantTimes.formatUtc(null));
    }

    @Test
    void roundTripIsStable() {
        LocalDateTime stored = InstantTimes.parseStoredUtc("2026-12-15T14:00:00");
        assertEquals("2026-12-15T10:00:00Z", InstantTimes.formatUtc(stored));
        assertEquals(stored, InstantTimes.parseLenientUtc("2026-12-15T10:00:00Z"));
        assertEquals(stored, InstantTimes.parseStoredUtc("2026-12-15T10:00:00Z"));
    }

    @Test
    void lenientParserKeepsNaiveAsUtc() {
        assertEquals(LocalDateTime.of(2026, 11, 30, 13, 25, 27),
                InstantTimes.parseLenientUtc("2026-11-30T13:25:27"));
        assertEquals(LocalDateTime.of(2026, 11, 30, 13, 25, 27),
                InstantTimes.parseLenientUtc("2026-11-30T13:25:27Z"));
    }

    @Test
    void dubaiDayBoundsShiftFourHours() {
        LocalDate day = LocalDate.of(2026, 11, 30);
        assertEquals(LocalDateTime.of(2026, 11, 29, 20, 0, 0),
                InstantTimes.dubaiDayBoundUtc(day, true));
        assertEquals(LocalDateTime.of(2026, 11, 30, 19, 59, 59),
                InstantTimes.dubaiDayBoundUtc(day, false));
    }
}
