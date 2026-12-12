import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/shared/technician_intl.dart';

/// Translates a server notification `type` via `notification.<type>` keys,
/// falling back to `"Notification"` and never to raw enum text.
String inboxTypeLabel(UiStrings t, String? rawType) {
  final type = (rawType ?? '').trim();
  if (type.isNotEmpty) {
    final exact = t.raw('notification.$type');
    if (exact.isNotEmpty) return exact;
    final lower = t.raw('notification.${type.toLowerCase()}');
    if (lower.isNotEmpty) return lower;
  }
  return t(TechnicianKeys.technicianInboxFallbackTitle);
}

IconData inboxTypeIcon(String? rawType) {
  final type = (rawType ?? '').trim().toUpperCase();
  switch (type) {
    case 'JOB_ASSIGNED':
    case 'JOB_REASSIGNED':
    case 'ASSIGNMENT':
      return Icons.assignment_ind_outlined;
    case 'JOB_REJECTED':
    case 'JOB_REOPENED':
    case 'REVIEW':
      return Icons.rate_review_outlined;
    case 'JOB_CANCELLED':
    case 'JOB_UNASSIGNED':
      return Icons.event_busy_outlined;
    case 'JOB_PUBLISHED':
    case 'JOB_CLOSED':
      return Icons.verified_outlined;
    case 'REMINDER':
      return Icons.alarm_outlined;
    default:
      return Icons.notifications_outlined;
  }
}

/// Relative time through the injected clock: the only relative-time
/// path in the feature. Production passes `DateTime.now()`; tests pin
/// `now` so labels never depend on the wall clock at assertion time.
String inboxTimeLabel(
  UiStrings t,
  String? rawCreatedAt,
  String locale, {
  DateTime? now,
}) {
  final moment = parseWallTime(rawCreatedAt);
  if (moment == null) return '';

  final dubaiNow = (now ?? DateTime.now()).toUtc().add(technicianDubaiOffset);
  final diff = dubaiNow.difference(moment);

  if (!diff.isNegative && diff.inMinutes < 1) {
    return t(TechnicianKeys.technicianInboxJustNow);
  }
  if (!diff.isNegative && diff.inHours < 1) {
    return t(TechnicianKeys.technicianInboxMinutesAgo, {
      'count': diff.inMinutes,
    });
  }

  final today = DateTime(dubaiNow.year, dubaiNow.month, dubaiNow.day);
  final momentDay = DateTime(moment.year, moment.month, moment.day);
  if (momentDay == today) {
    if (!diff.isNegative && diff.inHours <= 3) {
      return t(TechnicianKeys.technicianInboxHoursAgo, {'count': diff.inHours});
    }
    return t(TechnicianKeys.technicianInboxTodayAt, {
      'time': DateFormat('HH:mm', 'en').format(moment),
    });
  }

  return inboxAbsoluteTimeLabel(moment, locale);
}

/// Absolute localized date+time ("EEE d MMM · HH:mm") from the served
/// Dubai wall-clock moment. Pure function of the served timestamp —
/// it cannot drift with the run date, which is why inbox rows and
/// goldens use it instead of relative buckets.
String inboxAbsoluteTimeLabel(DateTime moment, String locale) {
  final lang = locale.split(RegExp(r'[_-]')).first.toLowerCase();
  final intlLocale = lang == 'ar' ? 'ar' : 'en';
  try {
    return DateFormat('EEE d MMM · HH:mm', intlLocale).format(moment);
  } on Exception {
    return DateFormat('EEE d MMM · HH:mm', 'en').format(moment);
  }
}

Map<String, dynamic> inboxPayload(Map<String, dynamic> row) {
  final raw = row['payloadJson']?.toString() ?? '';
  if (raw.trim().isEmpty) return const {};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } on FormatException {
    /* Ignore malformed payloadJson and keep the event title. */
  }
  return const {};
}

String inboxBodyText(Map<String, dynamic> payload) {
  final parts = <String>[
    for (final key in const ['reference', 'reason', 'message', 'body'])
      if ((payload[key]?.toString().trim() ?? '').isNotEmpty)
        payload[key].toString().trim(),
  ];
  return parts.join(' · ');
}

/// Typed row model for the inbox list (T7): the stringly-typed server
/// map is parsed exactly once here, so row code never touches raw keys.
class InboxItemViewModel {
  const InboxItemViewModel({
    required this.id,
    required this.title,
    required this.body,
    required this.icon,
    required this.createdAt,
    required this.timeLabel,
    required this.unread,
  });

  final String id;
  final String title;
  final String body;
  final IconData icon;

  /// Served Dubai wall-clock moment (see [parseWallTime]), or null
  /// when the row carried no parseable timestamp.
  final DateTime? createdAt;

  /// Preformatted absolute localized label (drift-free).
  final String timeLabel;
  final bool unread;
}

InboxItemViewModel inboxViewModelOf(
  Map<String, dynamic> row,
  UiStrings t,
  String locale,
) {
  final payload = inboxPayload(row);
  final moment = parseWallTime(row['createdAt']?.toString());
  return InboxItemViewModel(
    id: (row['id'] ?? '').toString(),
    title: inboxTypeLabel(t, row['type']?.toString()),
    body: inboxBodyText(payload),
    icon: inboxTypeIcon(row['type']?.toString()),
    createdAt: moment,
    timeLabel: moment == null ? '' : inboxAbsoluteTimeLabel(moment, locale),
    unread: row['readAt'] == null,
  );
}
