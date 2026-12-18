import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/finding_note.dart';
import 'package:technician_app/src/features/inspection/option_labels.dart';
import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';

Map<FieldRole, String> _segmentLabels(UiStrings t) => {
  FieldRole.issueType: t(TechnicianKeys.technicianSegmentIssueType),
  FieldRole.location: t(TechnicianKeys.technicianSegmentLocation),
  FieldRole.component: t(TechnicianKeys.technicianSegmentComponent),
  FieldRole.condition: t(TechnicianKeys.technicianSegmentCondition),
  FieldRole.cause: t(TechnicianKeys.technicianSegmentCause),
  FieldRole.corrective: t(TechnicianKeys.technicianSegmentAction),
  FieldRole.urgency: t(TechnicianKeys.technicianSegmentUrgency),
  FieldRole.dtcCount: t(TechnicianKeys.technicianSegmentDtcCount),
  FieldRole.dtcCode: t(TechnicianKeys.technicianSegmentDtcCode),
};

String composeItemReportLine({
  required UiStrings t,
  required String language,
  required ChecklistItem item,
  required ItemAssessmentController controller,
}) {
  final c = controller;
  final values = <FindingNoteValue>[];
  for (final field in item.issueFields) {
    if (field.role == FieldRole.measurement ||
        field.role == FieldRole.severity) {
      continue;
    }
    final options = c.optionsFor(field);
    for (final index in c.indexesFor(field)) {
      if (!c.dependencySatisfied(field, index)) {
        continue;
      }
      if (field.inputType == 'SELECT' && !field.allowMultiple) {
        final code = c.optionValues[field.fieldCode]?[index];
        if (code != null && code.isNotEmpty) {
          IssueOption? match;
          for (final o in options) {
            if (o.code == code) {
              match = o;
              break;
            }
          }
          values.add(
            FindingNoteValue(
              fieldCode: field.fieldCode,
              fieldRole: field.fieldRole,
              label: field.labelFor(language),
              valueIndex: index,
              optionCode: code,
              optionLabel: match == null
                  ? code
                  : issueOptionLabel(t, match, language),
              sortOrder: field.sortOrder,
            ),
          );
        }
      } else if (field.inputType == 'MULTI_SELECT' ||
          (field.inputType == 'SELECT' && field.allowMultiple)) {
        final codes = c.multiValues[field.fieldCode]?[index];
        if (codes != null) {
          for (final code in codes) {
            IssueOption? match;
            for (final o in options) {
              if (o.code == code) {
                match = o;
                break;
              }
            }
            values.add(
              FindingNoteValue(
                fieldCode: field.fieldCode,
                fieldRole: field.fieldRole,
                label: field.labelFor(language),
                valueIndex: index,
                optionCode: code,
                optionLabel: match == null
                    ? code
                    : issueOptionLabel(t, match, language),
                sortOrder: field.sortOrder,
              ),
            );
          }
        }
      } else if (field.inputType == 'NUMBER' || field.inputType == 'TEXT') {
        final raw = c.textValues[field.fieldCode]?[index]?.trim();
        if (raw != null && raw.isNotEmpty) {
          values.add(
            FindingNoteValue(
              fieldCode: field.fieldCode,
              fieldRole: field.fieldRole,
              label: field.labelFor(language),
              valueIndex: index,
              numericValue: field.inputType == 'NUMBER'
                  ? num.tryParse(raw)
                  : null,
              textValue: field.inputType == 'TEXT' ? raw : null,
              sortOrder: field.sortOrder,
            ),
          );
        }
      }
    }
  }
  return composeFindingNote(
    language: language,
    resultCode: c.selectedResultCode,
    values: values,
    standardLabels: _segmentLabels(t),
  );
}

/// Composed finding report-line preview (legacy keys preserved).
class ItemReportLinePreview extends StatelessWidget {
  const ItemReportLinePreview({required this.line, super.key});

  final String line;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Container(
      key: const Key('item-sheet-report-line'),
      padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
      decoration: BoxDecoration(
        color: TorquePalette.sunken,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t(TechnicianKeys.technicianReportLine),
            style: type.meta.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: TorqueTokens.s4),
          Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: Text(line, style: type.bodySm),
          ),
          const SizedBox(height: TorqueTokens.s4),
          Text(
            t(TechnicianKeys.technicianReportLineHint),
            style: type.meta.copyWith(color: TorquePalette.muted),
          ),
        ],
      ),
    );
  }
}
