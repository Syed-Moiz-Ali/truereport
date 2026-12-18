part of 'item_assessment_controller.dart';

/// T-07 measurement execution state on [ItemAssessmentController]: one
/// reading series per served measurement field, inline input errors, and the
/// band suggestion. Split into a part to respect the file cap.
extension ItemMeasurementExecution on ItemAssessmentController {
  /// Legacy alias: the primary measurement field's readings.
  Map<String?, double> get measurements =>
      valuesFor(primaryMeasurementFieldCode);

  String get primaryMeasurementFieldCode {
    for (final field in item.issueFields) {
      if (field.role == FieldRole.measurement) {
        return field.fieldCode;
      }
    }
    return legacyMeasurementFieldCode;
  }

  Map<String?, double> valuesFor(String fieldCode) =>
      measurementsByField.putIfAbsent(fieldCode, () => {});

  /// Stores one reading for [fieldCode] (default: the primary measurement
  /// field), rounded to the field's configured precision. Null clears it.
  void setMeasurement(String? index, double? value, {String? fieldCode}) {
    final code = fieldCode ?? primaryMeasurementFieldCode;
    final normalized = value == null
        ? null
        : roundMeasurement(value, item.measurementField(code)?.decimalPlaces);
    final values = valuesFor(code);
    if (normalized == null) {
      values.remove(index);
    } else {
      values[index] = normalized;
    }
    autoSaveArmed = true;
    markEdited();
    recomputeSuggestion();
  }

  /// Records (or clears) the inline error of one reading slot.
  void setMeasurementError(
    String fieldCode,
    String? index,
    MeasurementInputError error,
  ) {
    final slots = measurementErrors.putIfAbsent(fieldCode, () => {});
    if (error == MeasurementInputError.none) {
      slots.remove(index);
      if (slots.isEmpty) {
        measurementErrors.remove(fieldCode);
      }
    } else {
      slots[index] = error;
    }
  }

  MeasurementInputError measurementErrorFor(String fieldCode, String? index) =>
      measurementErrors[fieldCode]?[index] ?? MeasurementInputError.none;

  /// Band suggestion from current measurement values (never auto-selects
  /// a result; may refresh the score like the legacy sheet). Each reading
  /// is matched against its own field's bands only.
  void recomputeSuggestion() {
    MeasurementBand? worst;
    final indexes = measurementIndexes;
    for (final field in item.executableMeasurementFields) {
      final values = indexes
          .map((index) => measurementsByField[field.fieldCode]?[index])
          .whereType<double>();
      final band = worstBandForValues(item, values, fieldCode: field.fieldCode);
      if (band != null &&
          (worst == null ||
              resultSeverityRank(band.resultCode) >
                  resultSeverityRank(worst.resultCode))) {
        worst = band;
      }
    }
    suggestedResultCode = worst?.resultCode;
    suggestedScore = worst?.defaultScore;
    if (!scoreManuallyEdited && selectedResultCode != null && worst != null) {
      score =
          scoreBandForResult(item, selectedResultCode)?.defaultScore ??
          worst.defaultScore;
    }
  }
}
