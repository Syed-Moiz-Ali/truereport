/// M3-06 formatting + status vocabulary for the customer billing console.
///
/// The l10n key universe is frozen on this card (JC-06 precedent), so labels
/// reuse the closest existing keys and the exact billing keys are listed for
/// the next re-freeze in the card report.
library;

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';

/// `AED 149.00` from minor units (fils), Latin digits pinned LTR.
String wsMoney(String currency, int minor) {
  final whole = NumberFormat.decimalPattern('en').format(minor ~/ 100);
  final fraction = (minor % 100).abs().toString().padLeft(2, '0');
  return wsLtr('$currency $whole.$fraction');
}

/// `1 Dec 2026 – 31 Dec 2026`, or the one date that exists, or ''.
String wsPeriodRange(BuildContext context, DateTime? start, DateTime? end) {
  if (start != null && end != null) {
    return '${wsYmmmDate(context, start)} – ${wsYmmmDate(context, end)}';
  }
  return wsYmmmDate(context, start ?? end);
}

/// Subscription state pill: the closest existing key per state, tone carries
/// the severity. Exact keys (`billing.statusTrialing`, ...) are a re-freeze
/// item.
(String, WsTone) wsSubscriptionStatus(UiStrings t, BillingSummary summary) {
  return switch (summary.status) {
    'ACTIVE' => (t(WorkshopAdminKeys.active), WsTone.success),
    'TRIALING' => (t(WorkshopAdminKeys.active), WsTone.info),
    'PAST_DUE' => (t(WorkshopAdminKeys.unhealthy), WsTone.warning),
    'SUSPENDED' => (t(WorkshopAdminKeys.blocked), WsTone.danger),
    'CANCELLED' => (t(WorkshopAdminKeys.disabled), WsTone.neutral),
    _ => (summary.status, WsTone.neutral),
  };
}

/// Invoice lifecycle pill (DRAFT/ISSUED/PAID/VOID), same reuse policy.
(String, WsTone) wsInvoiceStatus(UiStrings t, String status) {
  return switch (status) {
    'DRAFT' => (t(WorkshopAdminKeys.draft), WsTone.neutral),
    'ISSUED' => (t(WorkshopAdminKeys.pendingApproval), WsTone.info),
    'PAID' => (t(WorkshopAdminKeys.finalized), WsTone.success),
    'VOID' => (t(WorkshopAdminKeys.statusCancelled), WsTone.neutral),
    _ => (status, WsTone.neutral),
  };
}

/// Tone for a meter at [used] of [limit]: danger at the limit, warning from
/// the §G.11 80% band, success below.
WsTone wsMeterTone(int used, int limit) {
  if (limit > 0 && used >= limit) {
    return WsTone.danger;
  }
  if (limit > 0 && used * 100 >= limit * 80) {
    return WsTone.warning;
  }
  return WsTone.success;
}
