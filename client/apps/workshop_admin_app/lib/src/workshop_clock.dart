import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' hide TextDirection;

/// The single time policy for every timestamp this app displays.
///
/// Wire rule (`docs/api/contracts.md`, timezone section):
///
/// * the server stores UTC instants and emits ISO-8601 **with an offset**
///   (`2026-11-18T10:00Z`); legacy rows may still arrive offset-less, in
///   which case the value is already a Dubai wall time;
/// * a create/update request sends a real instant with an offset
///   (`scheduledAtIso` renders UTC with `Z`).
///
/// One documented rule, used everywhere:
///
/// * **with** an offset (`Z`, `+04:00`, `-01:00`) → it is a real instant;
///   convert it to Asia/Dubai (UTC+4, no DST).
/// * **without** an offset → it is already a Dubai wall time; **do not add
///   four hours**.
///
/// Both branches return a [DateTime] whose *fields* are the Dubai wall clock
/// (one is `isUtc`, one is local — that difference is irrelevant because
/// formatting reads the fields). Never call [DateTime.toLocal] or
/// [DateTime.toUtc] on the result.
///
/// Scheduled/appointment times render with an explicit zone label via
/// [formatInstantWithZone] (`10:00 GST`); other timestamps keep the bare
/// [formatInstant] form.
///
/// The rule is explicitly testable in `test/workshop_clock_test.dart`:
/// `2026-11-18T10:00` renders 10:00 and `2026-11-18T06:00Z` renders 10:00.
abstract final class WorkshopClock {
  /// Offset suffixes Dart's ISO-8601 parser understands: `Z` or `±HH:MM`
  /// (with or without the colon).
  static final RegExp _offsetSuffix = RegExp(r'(?:[Zz]|[+-]\d{2}:?\d{2})$');

  /// Asia/Dubai is UTC+4 all year (no daylight saving).
  static const Duration dubaiOffset = Duration(hours: 4);

  /// Explicit zone label appended to scheduled/appointment times so a wall
  /// clock is never read as UTC. Dubai has no DST, so the label is constant.
  static const String zoneLabel = 'GST';

  /// True when [raw] carries an explicit UTC offset.
  static bool hasOffset(String raw) => _offsetSuffix.hasMatch(raw.trim());

  /// The Dubai wall-clock fields for [raw], or null when empty/unparseable.
  static DateTime? wallTime(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    final parsed = DateTime.tryParse(text);
    if (parsed == null) {
      return null;
    }
    if (hasOffset(text)) {
      return parsed.toUtc().add(dubaiOffset);
    }
    return DateTime(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
      parsed.millisecond,
      parsed.microsecond,
    );
  }

  /// Converts calendar/time-picker fields entered in Dubai to a UTC instant.
  static DateTime instantFromWall(DateTime wall) => DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
    wall.millisecond,
    wall.microsecond,
  ).subtract(dubaiOffset);

  /// Locale-aware `date + time` (`yMd` + `Hm`).
  ///
  /// Returns [fallback] when the value is empty or unparseable, so a caller can
  /// choose between "render nothing" and "render the raw string". Never returns
  /// a silently invented time.
  static String formatInstant(
    BuildContext context,
    String? raw, {
    String fallback = '',
  }) {
    final wall = wallTime(raw);
    if (wall == null) {
      return fallback;
    }
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.yMd(locale).add_Hm().format(wall);
  }

  /// Scheduled/appointment variant of [formatInstant] with an explicit zone
  /// label (`10:00 GST`) so a Dubai wall clock is never read as UTC.
  /// Same fallback contract as [formatInstant].
  static String formatInstantWithZone(
    BuildContext context,
    String? raw, {
    String fallback = '',
  }) {
    final formatted = formatInstant(context, raw, fallback: fallback);
    if (formatted.isEmpty || identical(formatted, fallback)) {
      return formatted;
    }
    return '$formatted $zoneLabel';
  }

  /// Locale-aware date only (`yMd`); same fallback contract as
  /// [formatInstant].
  static String formatDate(
    BuildContext context,
    String? raw, {
    String fallback = '',
  }) {
    final wall = wallTime(raw);
    if (wall == null) {
      return fallback;
    }
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.yMd(locale).format(wall);
  }
}
