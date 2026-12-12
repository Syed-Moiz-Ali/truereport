import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:workshop_admin_app/src/workshop_digits.dart';

/// Wraps [text] in LTR directional isolation so numbers, plates, and codes stay
/// readable inside RTL layouts.
String wsLtr(String text) => '\u2066$text\u2069';

/// Formats [wall] with `DateFormat.yMMMd(locale)` in LTR isolation.
String wsYmmmDate(BuildContext context, DateTime? wall) {
  if (wall == null) return '';
  final locale = Localizations.localeOf(context).toLanguageTag();
  try {
    return wsLtr(DateFormat.yMMMd(locale).format(wall));
  } on Object {
    return wsLtr(DateFormat.yMMMd('en').format(wall));
  }
}

/// Formats an integer compactly (e.g. `1.2K`, `3.4M`) using [locale] and pins
/// Latin digits in LTR isolation.
String wsCompactNumber(num value, {String? locale}) {
  if (value.abs() < 1000) {
    return wsLtr(pinDigits(value.toString()));
  }
  final formatted = NumberFormat.compact(locale: locale).format(value);
  return wsLtr(pinDigits(formatted));
}

/// Formats a percentage value (e.g. `84%`) in LTR isolation.
String wsPercentage(num value) => wsLtr(pinDigits('${value.round()}%'));

/// Formats a byte count into `B`, `KB`, `MB`, or `GB`.
String wsBytes(int bytes) {
  if (bytes < 1024) {
    return wsLtr('$bytes B');
  }
  final kb = bytes / 1024;
  if (kb < 1024) {
    return wsLtr('${kb.toStringAsFixed(kb >= 100 ? 0 : 1)} KB');
  }
  final mb = kb / 1024;
  if (mb < 1024) {
    return wsLtr('${mb.toStringAsFixed(mb >= 100 ? 0 : 1)} MB');
  }
  return wsLtr('${(mb / 1024).toStringAsFixed(1)} GB');
}

/// Formats a relative time (`min` / `h` / `d`) from localized templates
/// containing `{count}`.
String wsRelativeTime(
  DateTime? at, {
  required String minutes,
  required String hours,
  required String days,
  DateTime? now,
}) {
  if (at == null) {
    return '';
  }
  final current = now ?? DateTime.now();
  final diff = current.difference(at);
  if (diff.inMinutes < 60) {
    final value = diff.inMinutes < 1 ? 1 : diff.inMinutes;
    return pinDigits(minutes.replaceAll('{count}', wsLtr('$value')));
  }
  if (diff.inHours < 24) {
    return pinDigits(hours.replaceAll('{count}', wsLtr('${diff.inHours}')));
  }
  return pinDigits(days.replaceAll('{count}', wsLtr('${diff.inDays}')));
}

/// Formats a duration in minutes as `45m` or `2h 22m`.
String wsTurnaroundDuration(int? minutes) {
  if (minutes == null || minutes <= 0) {
    return '';
  }
  if (minutes < 60) {
    return wsLtr('${minutes}m');
  }
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? wsLtr('${h}h') : wsLtr('${h}h ${m}m');
}

/// Formats `make model`, falling back to [customer] when vehicle is empty.
String wsJobTitle({
  required String make,
  required String model,
  required String customer,
}) {
  final vehicle = '$make $model'.trim();
  return vehicle.isEmpty ? customer : vehicle;
}

/// Joins non-empty metadata parts with a middle dot separator.
String wsMetaLine(Iterable<String?> parts) {
  return parts
      .map((part) => (part ?? '').trim())
      .where((part) => part.isNotEmpty)
      .join(' · ');
}

/// Renders [text] with LTR directional isolation and tabular figures.
class WsLtrText extends StatelessWidget {
  const WsLtrText(
    this.text, {
    this.style,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    super.key,
  });

  final String text;
  final TextStyle? style;
  final int maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      overflow: overflow,
      style: style,
    );
  }
}
