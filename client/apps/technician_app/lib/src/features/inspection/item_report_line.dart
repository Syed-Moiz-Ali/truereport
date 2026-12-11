import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/finding_note.dart';
import 'package:technician_app/src/features/inspection/option_labels.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';

Map<String, String> _segmentLabels(UiStrings t) => {
  'ISSUE_TYPE': t(TechnicianKeys.technicianSegmentIssueType),
  'LOCATION': t(TechnicianKeys.technicianSegmentLocation),
  'COMPONENT': t(TechnicianKeys.technicianSegmentComponent),
  'CONDITION': t(TechnicianKeys.technicianSegmentCondition),
  'CAUSE': t(TechnicianKeys.technicianSegmentCause),
  'ACTION': t(TechnicianKeys.technicianSegmentAction),
  'URGENCY': t(TechnicianKeys.technicianSegmentUrgency),
  'DTC_COUNT': t(TechnicianKeys.technicianSegmentDtcCount),
  'DTC_CODE': t(TechnicianKeys.technicianSegmentDtcCode),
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
    if (field.fieldCode == 'MEASUREMENT' || field.fieldCode == 'SEVERITY') {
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
