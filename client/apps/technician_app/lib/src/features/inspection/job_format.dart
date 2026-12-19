import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/item_sync_state.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui_helpers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'job_item_row.dart';

/// Localized item title (Arabic label when loaded, else English label).
String jobItemTitle(ChecklistItem item, bool isAr) =>
    isAr && item.labelAr.trim().isNotEmpty ? item.labelAr : item.labelEn;

/// Localized section title (Arabic name when loaded, else English).
String jobSectionTitle(Category category, bool isAr) =>
    isAr && category.nameAr.trim().isNotEmpty
    ? category.nameAr
    : category.nameEn;

/// Result presentation for one checklist item, derived from the served
/// `result` enum records: chip tone/label plus the leading dot colour.
({TorqueStatusTone chipTone, Color dotColor, bool hollow}) jobItemPresentation({
  required String? resultCode,
  required List<ReferenceRecord>? results,
  required bool isCurrent,
}) {
  if (resultCode == null) {
    return isCurrent
        ? (
            chipTone: TorqueStatusTone.pending,
            dotColor: TorquePalette.warning,
            hollow: false,
          )
        : (
            chipTone: TorqueStatusTone.neutral,
            dotColor: TorquePalette.ink3,
            hollow: true,
          );
  }
  return switch (resultTone(results, resultCode)) {
    StatusTone.success => (
      chipTone: TorqueStatusTone.done,
      dotColor: TorquePalette.done,
      hollow: false,
    ),
    StatusTone.warning => (
      chipTone: TorqueStatusTone.pending,
      dotColor: TorquePalette.warning,
      hollow: false,
    ),
    StatusTone.danger || StatusTone.critical => (
      chipTone: TorqueStatusTone.blocked,
      dotColor: TorquePalette.danger,
      hollow: false,
    ),
    StatusTone.neutral || StatusTone.info => (
      chipTone: TorqueStatusTone.neutral,
      dotColor: TorquePalette.muted,
      hollow: false,
    ),
  };
}

/// Served result label for a code, humanized when unknown.
String jobResultLabel(
  UiStrings t,
  List<ReferenceRecord>? results,
  String code,
) => resultLabel(results, code);

/// First item without a served result, in the given order.
ChecklistItem? firstUnansweredIn(Iterable<ChecklistItem> items) {
  for (final item in items) {
    if (item.assessment?.resultCode == null) return item;
  }
  return null;
}

/// One checklist item as the board row renders it: served result
/// presentation, localized title, sync badge and the T-10 blocked state.
///
/// [blocked] is only passed on staged checklists; a blocked row always shows
/// the `blocked` chip (never a pass label) and its [blockedReason] when one is
/// recorded.
JobBoardItem jobBoardItem({
  required ChecklistItem item,
  required int index,
  required String? highlightCode,
  required bool isAr,
  required UiStrings t,
  required List<ReferenceRecord>? results,
  required ItemSyncState? syncState,
  bool blocked = false,
  String? blockedReason,
}) {
  final code = item.assessment?.resultCode;
  final isCurrent = item.itemCode == highlightCode;
  final tone = jobItemPresentation(
    resultCode: code,
    results: results,
    isCurrent: isCurrent,
  );
  return JobBoardItem(
    itemCode: item.itemCode,
    index: index,
    title: jobItemTitle(item, isAr),
    chipTone: blocked ? TorqueStatusTone.blocked : tone.chipTone,
    dotColor: blocked ? TorquePalette.danger : tone.dotColor,
    hollow: blocked ? false : tone.hollow,
    // The blocked chip renders in the row body (the 72px trailing slot
    // cannot fit it next to the chevron), never a pass label.
    statusLabel: blocked
        ? ''
        : (code == null ? '' : jobResultLabel(t, results, code)),
    current: isCurrent && !blocked,
    safetyCritical: item.safetyCritical,
    safetyLabel: item.safetyCritical
        ? t(TechnicianKeys.technicianSafetyCritical)
        : '',
    syncState: syncState,
    blockedLabel: blocked ? t(TechnicianKeys.blocked) : '',
    blockedReason: blocked ? blockedReason : null,
  );
}
