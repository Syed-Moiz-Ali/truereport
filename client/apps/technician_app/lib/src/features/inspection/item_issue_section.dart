import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/option_labels.dart';
import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';

/// Issue details section (T4): served fields in template order —
/// choice chips (single/multi/boolean) and numeric/text fields with
/// unit helpers. Dependency-unmet fields stay hidden; no free text
/// unless the field allows it. Ported 1:1 from the legacy
/// `ItemIssueDetails` rendering rules, driven by the controller.
class ItemIssueSection extends StatelessWidget {
  const ItemIssueSection({
    required this.controller,
    required this.language,
    required this.showValidation,
    required this.enabled,
    required this.controllerFor,
    required this.focusNodeFor,
    required this.onChanged,
    super.key,
  });

  final ItemAssessmentController controller;
  final String language;
  final bool showValidation;
  final bool enabled;
  final TextEditingController Function(IssueField field, String? index)
  controllerFor;
  final FocusNode Function(IssueField field, String? index) focusNodeFor;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final c = controller;
    final widgets = <Widget>[];

    for (final field in c.item.issueFields) {
      if (field.role == FieldRole.measurement ||
          (field.inputType == 'TEXT' && !field.allowFreeText)) {
        continue;
      }
      for (final index in c.indexesFor(field)) {
        if (!c.dependencySatisfied(field, index)) {
          continue;
        }
        final required = c.requiredFor(field);
        final fieldLabel = index == null
            ? field.labelFor(language)
            : '${field.labelFor(language)} · $index';
        final fullLabel = required ? '$fieldLabel *' : fieldLabel;
        final serverErr = c.fieldErrors[field.fieldCode]?.messageFor(language);
        final missingErr = showValidation && c.isMissing(field, index)
            ? t(TechnicianKeys.technicianIssueFieldRequired)
            : null;
        final errorText = serverErr ?? missingErr;

        if (field.inputType == 'NUMBER' || field.inputType == 'TEXT') {
          widgets.add(
            TorqueField(
              key: ValueKey<String>(
                'issue-field-${field.fieldCode}-${index ?? 'single'}',
              ),
              label: fullLabel,
              controller: controllerFor(field, index),
              focusNode: focusNodeFor(field, index),
              enabled: enabled,
              helperText: field.unitSetCode,
              errorText: errorText,
              keyboardType: field.inputType == 'NUMBER'
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              onChanged: (value) {
                c.setTextValue(field.fieldCode, index, value);
                onChanged();
              },
            ),
          );
          widgets.add(const SizedBox(height: TorqueTokens.s12));
          continue;
        }

        final options = c.optionsFor(field);
        if (options.isEmpty) {
          continue;
        }
        final multi = c.isMulti(field);
        final selectedSet = c.multiValues[field.fieldCode]?[index] ?? const {};
        final selectedSingle = c.optionValues[field.fieldCode]?[index];

        widgets.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                fullLabel,
                style: type.bodySm.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: TorqueTokens.s8),
              Wrap(
                spacing: TorqueTokens.s8,
                runSpacing: TorqueTokens.s8,
                children: [
                  for (final option in options)
                    () {
                      final isSelected = multi
                          ? selectedSet.contains(option.code)
                          : selectedSingle == option.code;
                      final label =
                          field.inputType == 'BOOLEAN' &&
                              option.labelEn.isEmpty &&
                              option.labelAr.isEmpty
                          ? (option.code == 'YES'
                                ? t(TechnicianKeys.commonYes)
                                : t(TechnicianKeys.commonNo))
                          : issueOptionLabel(t, option, language);
                      return _IssueChip(
                        key: ValueKey<String>(
                          'issue-chip-${field.fieldCode}-${index ?? 'single'}-${option.code}',
                        ),
                        label: label,
                        selected: isSelected,
                        onTap: !enabled
                            ? null
                            : () {
                                if (multi) {
                                  c.toggleMultiValue(
                                    field.fieldCode,
                                    index,
                                    option.code,
                                    !isSelected,
                                  );
                                } else {
                                  c.setOptionValue(
                                    field.fieldCode,
                                    index,
                                    option.code,
                                  );
                                }
                                onChanged();
                              },
                      );
                    }(),
                ],
              ),
              if (errorText != null && errorText.isNotEmpty) ...[
                const SizedBox(height: TorqueTokens.s8),
                Text(
                  errorText,
                  style: type.meta.copyWith(color: TorquePalette.danger),
                ),
              ],
            ],
          ),
        );
        widgets.add(const SizedBox(height: TorqueTokens.s12));
      }
    }

    if (widgets.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(title: t(TechnicianKeys.technicianIssueDetails)),
        const SizedBox(height: TorqueTokens.s12),
        ...widgets.take(widgets.length - 1),
      ],
    );
  }
}

class _IssueChip extends StatelessWidget {
  const _IssueChip({
    required this.label,
    required this.selected,
    this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? TorquePalette.accentSoft : TorquePalette.surface,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: TorqueTokens.s12,
              vertical: TorqueTokens.s8,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
              border: Border.all(
                color: selected
                    ? TorquePalette.accent
                    : TorquePalette.borderStrong,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const Icon(
                    Icons.check,
                    size: 16,
                    color: TorquePalette.accent,
                  ),
                  const SizedBox(width: TorqueTokens.s4),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: type.bodySm.copyWith(
                      color: TorquePalette.ink,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
