package com.truereport.shared.time;

import java.time.DateTimeException;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.time.format.DateTimeFormatter;

/**
 * Single UTC-instant contract for every timestamp the API accepts or emits
 * (remediation QA-A1).
 *
 * <ul>
 *   <li>Input with an offset ({@code Z}, {@code +04:00}) is a real instant and
 *   is stored as the same instant in UTC.</li>
 *   <li>Input <em>without</em> an offset is a Dubai wall time (Asia/Dubai,
 *   UTC+4, no DST — the no-offset assumption) and is converted to UTC for
 *   storage. Old clients send naive schedules; they keep working.</li>
 *   <li>Every emitted value is ISO-8601 with an explicit zone
 *   ({@code 2026-11-18T10:00:00Z}), never a bare wall clock.</li>
 *   <li>{@link #parseLenientUtc(String)} reads back stored values: an offset
 *   is honored, a naive value is already UTC. Use it when parsing snapshots,
 *   exports or anything the server itself wrote.</li>
 * </ul>
 */
public final class InstantTimes {

    /** UAE is UTC+04 all year; there is no daylight-saving change. */
    public static final ZoneOffset DUBAI = ZoneOffset.ofHours(4);

    private InstantTimes() {
    }

    /**
     * Parses a client-supplied timestamp into the UTC instant to store.
     *
     * @throws DateTimeParseException when the value is neither a naive local
     *         date-time nor an offset date-time.
     */
    public static LocalDateTime parseStoredUtc(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        String trimmed = value.trim();
        try {
            return OffsetDateTime.parse(trimmed).withOffsetSameInstant(ZoneOffset.UTC)
                    .toLocalDateTime();
        } catch (DateTimeParseException notOffset) {
            return LocalDateTime.parse(trimmed).minusHours(DUBAI.getTotalSeconds() / 3600);
        }
    }

    /**
     * Parses a server-written timestamp (snapshot, export, round-trip).
     * An offset is honored; a naive value is already UTC.
     *
     * @throws DateTimeParseException when the value is neither form.
     */
    public static LocalDateTime parseLenientUtc(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        String trimmed = value.trim();
        try {
            return OffsetDateTime.parse(trimmed).withOffsetSameInstant(ZoneOffset.UTC)
                    .toLocalDateTime();
        } catch (DateTimeParseException notOffset) {
            return LocalDateTime.parse(trimmed);
        }
    }

    /** Formats a stored UTC instant as ISO-8601 with {@code Z}; null stays null. */
    public static String formatUtc(LocalDateTime value) {
        if (value == null) {
            return null;
        }
        try {
            return value.atOffset(ZoneOffset.UTC).format(DateTimeFormatter.ISO_OFFSET_DATE_TIME);
        } catch (DateTimeException exception) {
            return value.toString();
        }
    }

    /**
     * UTC instant of a Dubai calendar-day boundary, for date filters.
     * A day filter means "that day in Dubai", not "that day in UTC".
     */
    public static LocalDateTime dubaiDayBoundUtc(LocalDate day, boolean startOfDay) {
        LocalDateTime wall = startOfDay ? day.atStartOfDay() : day.atTime(23, 59, 59);
        return wall.minusHours(DUBAI.getTotalSeconds() / 3600);
    }
}
