import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/option_labels.dart';
import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';
import 'package:technician_app/src/ui_helpers.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';
import 'item_payload.dart';
import 'item_report_line.dart';
import 'measurement_rules.dart';

/// Severity label for the selected severity code (legacy behaviour).
String? severityLabelFor(
  UiStrings t,
  String language,
  ItemAssessmentController controller,
) {
  final code = controller.severityCode;
  final field = controller.item.fieldByRole(FieldRole.severity);
  if (code == null || field == null) {
    return null;
  }
  for (final option in field.options) {
    if (option.code == code) {
      return issueOptionLabel(t, option, language);
    }
  }
  return null;
}

/// Read-only item summary (T4): result chip + key-value rows for the
/// saved measurement/score/issue values, values only (no inputs).
class ItemReadOnlySection extends StatelessWidget {
  const ItemReadOnlySection({
    required this.controller,
    required this.language,
    required this.resultRecords,
    super.key,
  });

  final ItemAssessmentController controller;
  final String language;
  final List<ReferenceRecord>? resultRecords;

  // Tone fallback is client behaviour: the served tone (resultTone over
  // enumsProvider('result') records) wins; this only colours results whose
  // served tone is neutral. Labels always come from resultLabel(records).
  TorqueStatusTone _statusToneOf(StatusTone tone, String? result) {
    var effective = tone;
    if (effective == StatusTone.neutral && result != null) {
      effective = switch (result) {
        // gate-allow: behaviour - tone fallback only; label served via resultLabel.
        'NO_ISSUE_OBSERVED' || 'PASS' => StatusTone.success,
        // gate-allow: behaviour - tone fallback only; label served via resultLabel.
        'ATTENTION_RECOMMENDED' || 'ADVISORY' => StatusTone.warning,
        // gate-allow: behaviour - tone fallback only; label served via resultLabel.
        'DEFECT_FOUND' || 'FAIL' => StatusTone.danger,
        _ => effective,
      };
    }
    return switch (effective) {
      StatusTone.success => TorqueStatusTone.done,
      StatusTone.warning => TorqueStatusTone.pending,
      StatusTone.danger || StatusTone.critical => TorqueStatusTone.blocked,
      _ => TorqueStatusTone.neutral,
    };
  }

  List<({String label, String value})> _readOnlyValues(UiStrings t) {
    final c = controller;
    final item = c.item;
    final values = <({String label, String value})>[];
    if (item.executableMeasurementFields.isNotEmpty) {
      for (final field in item.executableMeasurementFields) {
        for (final index in c.measurementIndexes) {
          final measurement = c.measurementsByField[field.fieldCode]?[index];
          if (measurement == null) {
            continue;
          }
          final unit = field.unitCode;
          final name =
              field.source?.labelFor(language) ??
              t(TechnicianKeys.technicianMeasurement);
          values.add((
            label: index == null ? name : '$name · $index',
            value:
                '${formatItemNumber(measurement)}${unit == null ? '' : ' $unit'}',
          ));
        }
      }
    }
    if (c.score != null) {
      values.add((
        label: t(TechnicianKeys.technicianItemScore),
        value: '${c.score}',
      ));
    }
    for (final field in item.issueFields) {
      if (field.role == FieldRole.measurement ||
          (field.inputType == 'TEXT' && !field.allowFreeText)) {
        continue;
      }
      final options = c.optionsFor(field);
      for (final index in c.indexesFor(field)) {
        if (!c.dependencySatisfied(field, index)) {
          continue;
        }
        final label = index == null
            ? field.labelFor(language)
            : '${field.labelFor(language)} · $index';
        if (c.isMulti(field)) {
          final selected =
              c.multiValues[field.fieldCode]?[index] ?? const <String>{};
          if (selected.isEmpty) continue;
          final labels = <String>[
            for (final option in options)
              if (selected.contains(option.code))
                issueOptionLabel(t, option, language),
          ];
          values.add((label: label, value: labels.join(', ')));
          continue;
        }
        switch (field.inputType) {
          case 'NUMBER':
            final text = c.textValues[field.fieldCode]?[index]?.trim() ?? '';
            if (text.isEmpty) continue;
            final unit = field.unitSetCode;
            values.add((
              label: label,
              value: '$text${unit == null ? '' : ' $unit'}',
            ));
          case 'TEXT':
            final text = c.textValues[field.fieldCode]?[index]?.trim() ?? '';
            if (text.isEmpty) continue;
            values.add((label: label, value: text));
          default:
            final code = c.optionValues[field.fieldCode]?[index] ?? '';
            if (code.isEmpty) continue;
            IssueOption? match;
            for (final option in options) {
              if (option.code == code) {
                match = option;
                break;
              }
            }
            values.add((
              label: label,
              value: match == null
                  ? code
                  : issueOptionLabel(t, match, language),
            ));
        }
      }
    }
    if (item.allowFreeTextNote) {
      final other = (c.noteLanguage == 'ar' ? c.notesEn : c.notesAr) ?? '';
      final note = c.currentNote.trim().isNotEmpty
          ? c.currentNote.trim()
          : other.trim();
      if (note.isNotEmpty) {
        values.add((label: t(TechnicianKeys.technicianNotes), value: note));
      }
    }
    return values;
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final c = controller;
    final item = c.item;
    final kvRows = _readOnlyValues(t);
    final resLabel = c.selectedResultCode == null
        ? t(TechnicianKeys.notChecked)
        : resultLabel(resultRecords, c.selectedResultCode!);
    final resTone = _statusToneOf(
      resultTone(resultRecords, c.selectedResultCode),
      c.selectedResultCode,
    );
    final serverLine = item.assessment?.reportLine?.trim() ?? '';
    final reportLine = serverLine.isNotEmpty
        ? serverLine
        : composeItemReportLine(
            t: t,
            language: language,
            item: item,
            controller: c,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(title: t(TechnicianKeys.technicianResult)),
        const SizedBox(height: TorqueTokens.s12),
        TorqueSurface(
          padding: const EdgeInsetsDirectional.all(TorqueTokens.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t(TechnicianKeys.technicianResult),
                      style: type.meta,
                    ),
                  ),
                  TorqueStatusChip(label: resLabel, tone: resTone),
                ],
              ),
              if (kvRows.isNotEmpty) ...[
                const SizedBox(height: TorqueTokens.s12),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: TorquePalette.border,
                ),
                const SizedBox(height: TorqueTokens.s12),
                for (var i = 0; i < kvRows.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(kvRows[i].label, style: type.meta)),
                      const SizedBox(width: TorqueTokens.s12),
                      Flexible(
                        child: Text(
                          kvRows[i].value,
                          style: type.bodySm.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (i < kvRows.length - 1)
                    const SizedBox(height: TorqueTokens.s8),
                ],
              ],
            ],
          ),
        ),
        if (reportLine.isNotEmpty) ...[
          const SizedBox(height: TorqueTokens.s12),
          ItemReportLinePreview(line: reportLine),
        ],
      ],
    );
  }
}
