import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui_helpers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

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
