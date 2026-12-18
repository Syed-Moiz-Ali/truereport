/// Parses an HTTP `Retry-After` value into a wait duration.
///
/// Accepts both wire forms: delta-seconds (`120`) and an HTTP date
/// (RFC 1123, `Fri, 18 Dec 2026 09:00:30 GMT`). Returns null when the value
/// is absent, unparsable, or already in the past.
Duration? parseRetryAfter(String? raw, {DateTime Function()? now}) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;
  final seconds = int.tryParse(value);
  if (seconds != null) {
    return seconds > 0 ? Duration(seconds: seconds) : null;
  }
  final date = _parseHttpDate(value);
  if (date == null) return null;
  final wait = date.difference((now ?? DateTime.now)());
  return wait > Duration.zero ? wait : null;
}

const List<String> _monthNames = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

final RegExp _httpDate = RegExp(
  r'^[A-Za-z]{3},\s*(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+'
  r'(\d{2}):(\d{2}):(\d{2})\s+GMT$',
);

/// RFC 1123 date without dart:io (the client also runs on the web).
DateTime? _parseHttpDate(String value) {
  final match = _httpDate.firstMatch(value);
  if (match == null) return null;
  final month = _monthNames.indexOf(match.group(2)!) + 1;
  if (month == 0) return null;
  return DateTime.utc(
    int.parse(match.group(3)!),
    month,
    int.parse(match.group(1)!),
    int.parse(match.group(4)!),
    int.parse(match.group(5)!),
    int.parse(match.group(6)!),
  );
}
