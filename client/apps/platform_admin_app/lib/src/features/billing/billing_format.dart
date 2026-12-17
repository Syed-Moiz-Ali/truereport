/// M3-07 formatting helpers for the platform billing console.
///
/// The l10n key universe is frozen on this card (M3-06 precedent): labels
/// reuse existing platform/common keys and the exact billing keys are listed
/// for the next re-freeze in the card report. Numbers, money and dates are
/// data, not copy, so they are formatted here.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

/// `AED 149.00` from minor units (fils), Latin digits, always LTR.
String billingMoney(String currency, int minor) {
  final safeCurrency = currency.trim().isEmpty ? 'AED' : currency.trim();
  final whole = NumberFormat.decimalPattern('en').format(minor ~/ 100);
  final fraction = (minor % 100).abs().toString().padLeft(2, '0');
  return '$safeCurrency $whole.$fraction';
}

/// Locale-aware short date; null renders as an em dash.
String billingDate(BuildContext context, DateTime? value) {
  if (value == null) return '—';
  final locale = Localizations.localeOf(context).toLanguageTag();
  try {
    return DateFormat.yMMMd(locale).format(value);
  } on Exception {
    return DateFormat.yMMMd('en').format(value);
  }
}

/// `1 Dec 2026 – 31 Dec 2026`, or the one date that exists, or ''.
String billingPeriodRange(
  BuildContext context,
  DateTime? start,
  DateTime? end,
) {
  if (start != null && end != null) {
    return '${billingDate(context, start)} – ${billingDate(context, end)}';
  }
  final one = start ?? end;
  return one == null ? '' : billingDate(context, one);
}

/// Meter tone: danger at the limit, warning from the §G.11 80% band, success
/// below. Pure behaviour on two numbers - no status vocabulary.
PtTone billingMeterTone(int used, int limit) {
  if (limit > 0 && used >= limit) return PtTone.danger;
  if (limit > 0 && used * 100 >= limit * 80) return PtTone.warning;
  return PtTone.success;
}

/// Parses an operator-typed AED amount (`149`, `149.5`, `1,490.05`) into fils.
/// Returns null for anything that is not a non-negative amount with at most
/// two decimals - the server re-validates, this only keeps the sheet honest.
int? parseAedInput(String raw) {
  final cleaned = raw.trim().replaceAll(',', '');
  if (cleaned.isEmpty) return null;
  final match = RegExp(r'^(\d+)(?:\.(\d{0,2}))?$').firstMatch(cleaned);
  if (match == null) return null;
  final whole = int.tryParse(match.group(1)!);
  if (whole == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  return whole * 100 + (int.tryParse(fraction) ?? 0);
}

/// Compact byte size (`512 MB`, `10 GB`) for the soft storage meter.
String billingBytes(int bytes) {
  if (bytes >= 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '$bytes B';
}

/// Latin-digit data (money, invoice numbers, periods) stays LTR inside an
/// RTL layout; surrounding copy keeps the ambient direction.
class BillingLtr extends StatelessWidget {
  const BillingLtr(this.child, {super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.ltr, child: child);
  }
}
