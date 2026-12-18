import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../platform_config_models.dart';

/// DECIMAL scale of `platform_measurement_bands.min_value/max_value`
/// (DECIMAL(12,3)). Values with more decimals are rounded by MySQL.
const int measurementBandDbScale = 3;

/// Formats a numeric bound without unnecessary trailing decimals.
String formatBandNumber(double value) {
  if (value.isNaN || value.isInfinite) return '0';
  if (value == value.roundToDouble()) {
    return value.round().toString();
  }
  var text = value.toStringAsFixed(4);
  while (text.contains('.') && (text.endsWith('0') || text.endsWith('.'))) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// Number of decimals carried by [value], capped at 6 for diagnostics.
int bandDecimalScale(double value) {
  if (!value.isFinite) return 0;
  final text = value.toStringAsFixed(6);
  final dot = text.indexOf('.');
  if (dot < 0) return 0;
  var end = text.length;
  while (end > dot + 1 && text[end - 1] == '0') {
    end--;
  }
  return end - dot - 1;
}

/// Decimals a band bound may carry for [fieldCode].
///
/// A NUMBER field's configured `decimalPlaces` wins when set (0 = not
/// configured), never above the DB scale. MEASUREMENT bands and unconfigured
/// fields are held to the DB scale only.
int allowedBandDecimals(String fieldCode, List<IssueField> issueFields) {
  final field = issueFields
      .where((f) => f.fieldCode == fieldCode && f.inputType == 'NUMBER')
      .firstOrNull;
  final configured = field?.decimalPlaces ?? 0;
  if (configured <= 0) return measurementBandDbScale;
  return math.min(configured, measurementBandDbScale);
}

enum MeasurementBandIssueSeverity { error, warning }

enum MeasurementBandIssueKind {
  missingUnit,
  unknownUnit,
  reversedRange,
  zeroWidthRange,
  overlap,
  gap,
  precision,
  fieldWithoutBand,
}

/// One diagnostic for a band list. [bandIndex] is null for list-level issues
/// (a numeric field that has no band at all).
@immutable
class MeasurementBandIssue {
  const MeasurementBandIssue({
    required this.kind,
    required this.severity,
    required this.fieldCode,
    this.bandIndex,
    this.otherBandIndex,
    this.lower,
    this.upper,
    this.unitCode = '',
    this.allowedDecimals,
    this.actualDecimals,
  });

  final MeasurementBandIssueKind kind;
  final MeasurementBandIssueSeverity severity;
  final String fieldCode;
  final int? bandIndex;
  final int? otherBandIndex;

  /// Bounds involved in range diagnostics (gap/overlap/touching).
  final double? lower;
  final double? upper;
  final String unitCode;
  final int? allowedDecimals;
  final int? actualDecimals;

  bool get isError => severity == MeasurementBandIssueSeverity.error;
}

@immutable
class MeasurementBandReport {
  const MeasurementBandReport(this.issues);

  static const MeasurementBandReport empty = MeasurementBandReport(
    <MeasurementBandIssue>[],
  );

  final List<MeasurementBandIssue> issues;

  bool get hasIssues => issues.isNotEmpty;
  bool get hasErrors => issues.any((i) => i.isError);
  List<MeasurementBandIssue> get errors =>
      issues.where((i) => i.isError).toList(growable: false);
  List<MeasurementBandIssue> get warnings =>
      issues.where((i) => !i.isError).toList(growable: false);

  List<MeasurementBandIssue> forBand(int index) =>
      issues.where((i) => i.bandIndex == index).toList(growable: false);

  List<MeasurementBandIssue> get listLevel =>
      issues.where((i) => i.bandIndex == null).toList(growable: false);
}

/// Validates a band list the way the server does (same field+unit+direction
/// grouping), plus the editor-only checks the server cannot express: gaps,
/// touching inclusive bounds, decimal precision and fields without any band.
///
/// Errors block a save; warnings are shown but save.
MeasurementBandReport analyzeMeasurementBands({
  required List<MeasurementBand> bands,
  required List<IssueField> issueFields,
  required Set<String> servedUnits,
  bool unitsLoaded = true,
}) {
  final issues = <MeasurementBandIssue>[];

  for (var i = 0; i < bands.length; i++) {
    final band = bands[i];
    final allowed = allowedBandDecimals(band.fieldCode, issueFields);

    if (band.unitCode.trim().isEmpty) {
      issues.add(
        MeasurementBandIssue(
          kind: MeasurementBandIssueKind.missingUnit,
          severity: MeasurementBandIssueSeverity.error,
          fieldCode: band.fieldCode,
          bandIndex: i,
        ),
      );
    } else if (unitsLoaded && !servedUnits.contains(band.unitCode.trim())) {
      issues.add(
        MeasurementBandIssue(
          kind: MeasurementBandIssueKind.unknownUnit,
          severity: MeasurementBandIssueSeverity.warning,
          fieldCode: band.fieldCode,
          bandIndex: i,
          unitCode: band.unitCode,
        ),
      );
    }

    if (band.minValue > band.maxValue) {
      issues.add(
        MeasurementBandIssue(
          kind: MeasurementBandIssueKind.reversedRange,
          severity: MeasurementBandIssueSeverity.error,
          fieldCode: band.fieldCode,
          bandIndex: i,
          lower: band.minValue,
          upper: band.maxValue,
        ),
      );
    } else if (band.minValue == band.maxValue) {
      issues.add(
        MeasurementBandIssue(
          kind: MeasurementBandIssueKind.zeroWidthRange,
          severity: MeasurementBandIssueSeverity.error,
          fieldCode: band.fieldCode,
          bandIndex: i,
          lower: band.minValue,
          upper: band.maxValue,
        ),
      );
    }

    final scale = math.max(
      bandDecimalScale(band.minValue),
      bandDecimalScale(band.maxValue),
    );
    if (scale > allowed) {
      issues.add(
        MeasurementBandIssue(
          kind: MeasurementBandIssueKind.precision,
          severity: MeasurementBandIssueSeverity.error,
          fieldCode: band.fieldCode,
          bandIndex: i,
          allowedDecimals: allowed,
          actualDecimals: scale,
        ),
      );
    }
  }

  final groups = <String, List<int>>{};
  for (var i = 0; i < bands.length; i++) {
    final band = bands[i];
    final key =
        '${band.fieldCode}|${band.unitCode.trim()}|${band.direction.trim()}';
    groups.putIfAbsent(key, () => <int>[]).add(i);
  }

  for (final indexes in groups.values) {
    final sorted = [...indexes]
      ..sort((a, b) => bands[a].minValue.compareTo(bands[b].minValue));
    for (var i = 1; i < sorted.length; i++) {
      final previousIndex = sorted[i - 1];
      final currentIndex = sorted[i];
      final previous = bands[previousIndex];
      final current = bands[currentIndex];
      if (previous.maxValue > current.minValue) {
        issues.add(
          MeasurementBandIssue(
            kind: MeasurementBandIssueKind.overlap,
            severity: MeasurementBandIssueSeverity.error,
            fieldCode: current.fieldCode,
            bandIndex: currentIndex,
            otherBandIndex: previousIndex,
            lower: current.minValue,
            upper: previous.maxValue,
            unitCode: current.unitCode,
          ),
        );
      } else if (previous.maxValue < current.minValue) {
        issues.add(
          MeasurementBandIssue(
            kind: MeasurementBandIssueKind.gap,
            severity: MeasurementBandIssueSeverity.warning,
            fieldCode: current.fieldCode,
            bandIndex: currentIndex,
            otherBandIndex: previousIndex,
            lower: previous.maxValue,
            upper: current.minValue,
            unitCode: current.unitCode,
          ),
        );
      }
    }
  }

  final bandedFields = bands.map((b) => b.fieldCode).toSet();
  for (final field in issueFields) {
    if (field.inputType != 'NUMBER') continue;
    if (field.unitSetCode.trim().isEmpty) continue;
    if (bandedFields.contains(field.fieldCode)) continue;
    issues.add(
      MeasurementBandIssue(
        kind: MeasurementBandIssueKind.fieldWithoutBand,
        severity: MeasurementBandIssueSeverity.warning,
        fieldCode: field.fieldCode,
      ),
    );
  }

  issues.sort((a, b) {
    final ai = a.bandIndex ?? -1;
    final bi = b.bandIndex ?? -1;
    if (ai != bi) return ai.compareTo(bi);
    if (a.isError != b.isError) return a.isError ? -1 : 1;
    return a.kind.index.compareTo(b.kind.index);
  });

  return MeasurementBandReport(issues);
}
