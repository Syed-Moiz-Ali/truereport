import 'package:technician_app/src/features/inspection/item_assessment_controller.dart';
import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';

import 'item_skip_actions.dart';
import 'item_skip_state.dart';
import 'measurement_rules.dart';

/// Payload construction for item assessments (T4): the exact
/// `AssessmentRequest` the legacy sheet built, factored out of the
/// controller so both stay under the 400-line cap. Pure functions over
/// served models — no widgets, no context.

/// Whether a field collects multiple values (ported verbatim).
bool isMultiField(IssueField field) =>
    field.inputType == 'MULTI_SELECT' ||
    field.allowMultiple ||
    field.options.length > 1 && field.inputType == 'MULTI_SELECT';

String _formatNumber(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';

/// Resolves a saved severity code to a served option code (verbatim
/// port of the legacy resolver: exact, normalized, then token match).
String? resolveSeverityOptionCode(IssueField field, String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  for (final option in field.options) {
    if (option.code == trimmed) {
      return option.code;
    }
  }
  String normalize(String value) => value.trim().toLowerCase().replaceAll(
    RegExp(r'[^a-z0-9\u0600-\u06FF]+'),
    '_',
  );
  final target = normalize(trimmed);
  for (final option in field.options) {
    if (normalize(option.code) == target ||
        normalize(option.labelEn) == target ||
        normalize(option.labelAr) == target) {
      return option.code;
    }
  }
  final tokens = target.split('_').where((t) => t.isNotEmpty).toSet();
  for (final option in field.options) {
    if (tokens.contains(normalize(option.code))) {
      return option.code;
    }
  }
  return null;
}

/// Top-level severity code from current selections (verbatim port).
String? severityCodeOf({
  required ChecklistItem item,
  required Map<String, Map<String?, String>> optionValues,
  required Map<String, Map<String?, Set<String>>> multiValues,
}) {
  final field = item.fieldByRole(FieldRole.severity);
  if (field == null) {
    return null;
  }
  if (isMultiField(field)) {
    for (final values
        in multiValues[field.fieldCode]?.values ?? const <Set<String>>[]) {
      if (values.isNotEmpty) {
        return values.first;
      }
    }
  }
  for (final value
      in optionValues[field.fieldCode]?.values ?? const <String>[]) {
    if (value.isNotEmpty) {
      return value;
    }
  }
  return null;
}

double? parseNumericText(String? text) {
  final trimmed = (text ?? '').trim();
  if (trimmed.isEmpty) {
    return null;
  }
  return double.tryParse(trimmed.replaceAll(',', '.'));
}

/// Issue values payload (verbatim port of the legacy builder, reading
/// text values instead of text controllers).
List<IssueValue> buildIssueValues({
  required ChecklistItem item,
  required Map<String, Map<String?, String>> optionValues,
  required Map<String, Map<String?, Set<String>>> multiValues,
  required Map<String, Map<String?, String>> textValues,
  required bool Function(IssueField field, String? index) dependencySatisfied,
  required List<String?> Function(IssueField field) indexesFor,
}) {
  final values = <IssueValue>[];
  for (final field in item.issueFields) {
    if (field.role == FieldRole.measurement) {
      continue;
    }
    if (field.inputType == 'TEXT' && !field.allowFreeText) {
      continue;
    }
    for (final index in indexesFor(field)) {
      if (!dependencySatisfied(field, index)) {
        continue;
      }
      if (isMultiField(field)) {
        for (final code in multiValues[field.fieldCode]?[index] ?? const {}) {
          values.add(
            IssueValue(
              fieldCode: field.fieldCode,
              valueIndex: index,
              optionValueCode: code,
              numericValue: null,
              unitCode: null,
              textValue: null,
            ),
          );
        }
        continue;
      }
      final text = textValues[field.fieldCode]?[index] ?? '';
      switch (field.inputType) {
        case 'NUMBER':
          final number = parseNumericText(text);
          if (number != null) {
            values.add(
              IssueValue(
                fieldCode: field.fieldCode,
                valueIndex: index,
                optionValueCode: null,
                numericValue: number,
                unitCode: field.unitSetCode,
                textValue: null,
              ),
            );
          }
        case 'TEXT':
          final trimmed = text.trim();
          if (trimmed.isNotEmpty) {
            values.add(
              IssueValue(
                fieldCode: field.fieldCode,
                valueIndex: index,
                optionValueCode: null,
                numericValue: null,
                unitCode: null,
                textValue: trimmed,
              ),
            );
          }
        default:
          final code = optionValues[field.fieldCode]?[index] ?? '';
          if (code.isNotEmpty) {
            values.add(
              IssueValue(
                fieldCode: field.fieldCode,
                valueIndex: index,
                optionValueCode: code,
                numericValue: null,
                unitCode: null,
                textValue: null,
              ),
            );
          }
      }
    }
  }
  return values;
}

/// Measurements payload: one row per executed field and point, each carrying
/// the field's own identity and unit (T-07; the legacy synthetic field keeps
/// the `MEASUREMENT` wire identity and the item's raw served unit).
List<Measurement> buildMeasurementsPayload({
  required ChecklistItem item,
  required Map<String, Map<String?, double>> measurementsByField,
  required List<String?> indexes,
}) {
  final values = <Measurement>[];
  for (final field in item.executableMeasurementFields) {
    for (final index in indexes) {
      final value = measurementsByField[field.fieldCode]?[index];
      if (value != null) {
        values.add(
          Measurement(
            fieldCode: field.fieldCode,
            valueIndex: index,
            numericValue: value,
            unitCode: field.unitCode,
          ),
        );
      }
    }
  }
  return values;
}

/// Assembles the save request exactly as the legacy sheet did.
AssessmentRequest buildAssessmentRequest({
  required ChecklistItem item,
  required String resultCode,
  required int? score,
  required String? severityCode,
  required String? notesEn,
  required String? notesAr,
  String? reasonCode,
  String? scoreOverrideReason,
  required int clientRevision,
  required List<IssueValue> issueValues,
  required List<Measurement> measurements,
}) {
  return AssessmentRequest(
    baseVersion: item.assessment?.version ?? 0,
    clientRevision: clientRevision,
    resultCode: resultCode,
    score: score,
    severityCode: severityCode,
    notesEn: notesEn,
    notesAr: notesAr,
    reasonCode: reasonCode,
    scoreOverrideReason: scoreOverrideReason,
    issueValues: issueValues,
    measurements: measurements,
  );
}

/// Formats a measurement/number for pre-fill text (verbatim port).
String formatItemNumber(double value) => _formatNumber(value);

/// Seeds an [ItemAssessmentController] from a saved assessment exactly
/// like the legacy sheet's initState: saved result/score/measurements/
/// issue values (with severity resolution), never auto-selects a
/// result, then computes the band suggestion.
ItemAssessmentController seedItemAssessmentController({
  required ChecklistItem item,
  required bool readOnly,
  bool stageBlocked = false,
  String? prerequisiteStageName,
  AssessmentSaver? saver,
  OfflineAssessmentQueuer? queuer,
  int Function()? nowMillis,
  String Function()? idempotencyKeyFactory,
}) {
  final c = ItemAssessmentController(
    item: item,
    readOnly: readOnly,
    stageBlocked: stageBlocked,
    prerequisiteStageName: prerequisiteStageName,
    saver: saver,
    queuer: queuer,
    nowMillis: nowMillis,
    idempotencyKeyFactory: idempotencyKeyFactory,
  );
  final saved = item.assessment;
  c.selectedResultCode = saved?.resultCode;
  c.skipState = skipStateForResult(saved?.resultCode);
  if (c.isSkipState) {
    c.skipReason = saved?.reasonCode;
  }
  c.score = saved?.score;
  c.scoreOverrideReason = saved?.scoreOverrideReason;
  c.notesEn = saved?.notesEn;
  c.notesAr = saved?.notesAr;
  final executable = item.executableMeasurementFields;
  for (final measurement in saved?.measurements ?? const <Measurement>[]) {
    if (measurement.numericValue == null) {
      continue;
    }
    // Saved rows carry the executed field's identity; a snapshot that no
    // longer serves it falls back to the only executable field (legacy
    // `MEASUREMENT` rows keep working through the synthetic field).
    final fieldCode =
        executable.any((field) => field.fieldCode == measurement.fieldCode)
        ? measurement.fieldCode
        : executable.length == 1
        ? executable.single.fieldCode
        : null;
    if (fieldCode == null) {
      continue;
    }
    c.measurementsByField.putIfAbsent(
      fieldCode,
      () => {},
    )[measurement.valueIndex] = measurement.numericValue!;
  }
  for (final value in saved?.issueValues ?? const <IssueValue>[]) {
    final field = item.field(value.fieldCode);
    if (field == null || field.role == FieldRole.measurement) {
      continue;
    }
    if (value.optionValueCode != null) {
      if (isMultiField(field)) {
        c.multiValues
            .putIfAbsent(field.fieldCode, () => {})
            .putIfAbsent(value.valueIndex, () => <String>{})
            .add(value.optionValueCode!);
      } else {
        final resolved = field.role == FieldRole.severity
            ? resolveSeverityOptionCode(field, value.optionValueCode!)
            : value.optionValueCode;
        if (resolved != null) {
          c.optionValues.putIfAbsent(
            field.fieldCode,
            () => {},
          )[value.valueIndex] = resolved;
        }
      }
    }
    if (value.numericValue != null || value.textValue != null) {
      c.textValues.putIfAbsent(
        field.fieldCode,
        () => {},
      )[value.valueIndex] = value.numericValue != null
          ? formatItemNumber(value.numericValue!)
          : value.textValue ?? '';
    }
  }
  final savedSeverity = saved?.severityCode;
  final severityField = item.fieldByRole(FieldRole.severity);
  if (savedSeverity != null &&
      savedSeverity.isNotEmpty &&
      c.severityCode == null &&
      severityField != null) {
    final resolved = resolveSeverityOptionCode(severityField, savedSeverity);
    if (resolved != null) {
      c.optionValues.putIfAbsent(severityField.fieldCode, () => {})[null] =
          resolved;
    }
  }
  c.recomputeSuggestion();
  return c;
}
