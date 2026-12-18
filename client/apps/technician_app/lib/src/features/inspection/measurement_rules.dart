import 'dart:math' as math;

import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';

/// Dynamic measurement execution rules (T-07): field-scoped bands, any
/// served point list, and per-field precision. Pure functions over served
/// models so the controller, the sheet and the tests share one definition.

/// Scale of measurement values and band bounds in the database
/// (`DECIMAL(12,3)`): the hard cap no reading may exceed.
const int measurementStorageScale = 3;

/// Wire identity of the legacy measurement field (server contract). Used
/// only when a snapshot serves a unit/bands but no role-MEASUREMENT field.
const String legacyMeasurementFieldCode = 'MEASUREMENT';

enum MeasurementInputError { none, invalid, tooManyDecimals }

/// One parsed reading: the normalized value (null when cleared/rejected)
/// and the input error the sheet shows inline.
class MeasurementInput {
  const MeasurementInput({required this.value, required this.error});

  final double? value;
  final MeasurementInputError error;
}

/// Decimals a reading may carry: the field's configured precision capped
/// by the storage scale. Unconfigured fields keep the storage scale.
int allowedMeasurementDecimals(int? configured) =>
    configured == null || configured < 0
    ? measurementStorageScale
    : math.min(configured, measurementStorageScale);

/// Parses one reading: comma or dot separator, empty clears, unparseable
/// text is invalid, more decimals than the storage scale is rejected, and
/// anything else is rounded to the field's configured precision.
MeasurementInput parseMeasurementInput(String raw, {int? decimalPlaces}) {
  final text = raw.trim().replaceAll(',', '.');
  if (text.isEmpty) {
    return const MeasurementInput(
      value: null,
      error: MeasurementInputError.none,
    );
  }
  final value = double.tryParse(text);
  if (value == null) {
    return const MeasurementInput(
      value: null,
      error: MeasurementInputError.invalid,
    );
  }
  final dot = text.indexOf('.');
  final entered = dot < 0 ? 0 : text.length - dot - 1;
  if (entered > measurementStorageScale) {
    return const MeasurementInput(
      value: null,
      error: MeasurementInputError.tooManyDecimals,
    );
  }
  return MeasurementInput(
    value: roundMeasurement(value, decimalPlaces),
    error: MeasurementInputError.none,
  );
}

/// Rounds a reading to the field's configured precision (never finer than
/// the storage scale).
double roundMeasurement(double value, int? decimalPlaces) {
  final factor = math
      .pow(10, allowedMeasurementDecimals(decimalPlaces))
      .toDouble();
  return (value * factor).roundToDouble() / factor;
}

/// Formats one band bound at the field's precision, but never hides a
/// stored digit: a bound finer than the configured precision keeps its
/// full stored value (`5.499` at 2 decimals stays `5.499`, not `5.50`).
String formatMeasurementBound(double value, int? decimalPlaces) {
  if (decimalPlaces == null || decimalPlaces < 0) {
    return value
        .toStringAsFixed(measurementStorageScale)
        .replaceFirst(RegExp(r'\.?0+$'), '');
  }
  final fixed = value.toStringAsFixed(
    allowedMeasurementDecimals(decimalPlaces),
  );
  if (double.parse(fixed) == value) {
    return fixed;
  }
  return value.toStringAsFixed(measurementStorageScale);
}

/// Localized-free range label of one band, e.g. `3.00 – 5.499 mm`.
String formatBandRange(MeasurementBand band, int? decimalPlaces) {
  final min = band.minValue;
  final max = band.maxValue;
  final range = <String>[
    if (min != null) formatMeasurementBound(min, decimalPlaces) else '·',
    if (max != null) formatMeasurementBound(max, decimalPlaces) else '·',
  ].join(' – ');
  final unit = band.unitCode == null ? '' : ' ${band.unitCode}';
  return '$range$unit';
}

/// One executable measurement field: a served role-MEASUREMENT issue field,
/// or the legacy synthetic field for snapshots that serve only a unit/bands.
class MeasurementField {
  const MeasurementField({
    required this.fieldCode,
    required this.unitCode,
    required this.decimalPlaces,
    this.source,
  });

  final String fieldCode;
  final String? unitCode;
  final int? decimalPlaces;

  /// Served issue field; null for the legacy synthetic measurement field.
  final IssueField? source;
}

extension ChecklistMeasurementExecution on ChecklistItem {
  /// Served fields carrying the MEASUREMENT role, in served order.
  List<IssueField> get measurementIssueFields => issueFields
      .where((field) => field.role == FieldRole.measurement)
      .toList(growable: false);

  /// Unit of one measurement field: the served item unit first, else the
  /// single unit its own bands carry (never another field's bands).
  String? unitForMeasurementField(String fieldCode) {
    if (measurementUnit != null) {
      return measurementUnit;
    }
    final units = measurementBands
        .where((band) => band.fieldCode == fieldCode)
        .map((band) => band.unitCode)
        .whereType<String>()
        .toSet();
    return units.length == 1 ? units.first : null;
  }

  /// Every measurement field the technician can execute. The legacy
  /// synthetic field keeps old snapshots (unit/bands, no field) working.
  List<MeasurementField> get executableMeasurementFields {
    final fields = measurementIssueFields;
    if (fields.isNotEmpty) {
      return [
        for (final field in fields)
          MeasurementField(
            fieldCode: field.fieldCode,
            unitCode: unitForMeasurementField(field.fieldCode),
            decimalPlaces: field.decimalPlaces,
            source: field,
          ),
      ];
    }
    if (measurementUnit != null || measurementBands.isNotEmpty) {
      return [
        MeasurementField(
          fieldCode: legacyMeasurementFieldCode,
          unitCode: unitForMeasurementField(legacyMeasurementFieldCode),
          decimalPlaces: null,
        ),
      ];
    }
    return const [];
  }

  MeasurementField? measurementField(String fieldCode) {
    for (final field in executableMeasurementFields) {
      if (field.fieldCode == fieldCode) {
        return field;
      }
    }
    return null;
  }

  /// A field demands a reading when it has its own bands or is required.
  bool measurementFieldRequired(MeasurementField field) =>
      measurementBands.any((band) => band.fieldCode == field.fieldCode) ||
      (field.source?.required ?? false);
}
