import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';
import 'measurement_rules.dart';

/// Band-suggestion note shown under the result list when the measured
/// band disagrees with the selected result (legacy keys preserved).
class ItemSuggestionNote extends StatelessWidget {
  const ItemSuggestionNote({
    required this.suggestedLabel,
    required this.suggestedScore,
    required this.onUse,
    super.key,
  });

  final String suggestedLabel;
  final int? suggestedScore;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return TorqueBanner(
      key: const Key('item-sheet-suggestion-note'),
      tone: TorqueBannerTone.info,
      icon: Icons.lightbulb_outline,
      message:
          '${t(TechnicianKeys.technicianSuggestedResult)}: $suggestedLabel'
          '${suggestedScore == null ? '' : ' · ${t(TechnicianKeys.technicianItemScore)} $suggestedScore'}',
      action: TorqueButton(
        key: const Key('item-sheet-use-suggestion'),
        label: t(TechnicianKeys.technicianItemUseSuggestion),
        variant: TorqueButtonVariant.text,
        onPressed: onUse,
      ),
    );
  }
}

/// Measurement section (T4/T-07): one numeric input per executable
/// measurement field and served point index, unit + configured precision as
/// helper, live band chip per evaluated value (field-scoped, pass/fail per
/// band, no invented bounds) with its formatted range, and the score field
/// when a score band exists for the selected result.
class ItemMeasurementSection extends StatelessWidget {
  const ItemMeasurementSection({
    required this.controller,
    required this.language,
    required this.showValidation,
    required this.enabled,
    required this.measurementControllerFor,
    required this.measurementFocusFor,
    required this.scoreController,
    required this.scoreFocusNode,
    required this.scoreReasonController,
    required this.scoreReasonFocusNode,
    super.key,
  });

  final ItemAssessmentController controller;
  final String language;
  final bool showValidation;
  final bool enabled;
  final TextEditingController Function(MeasurementField field, String? index)
  measurementControllerFor;
  final FocusNode? Function(MeasurementField field, String? index)
  measurementFocusFor;
  final TextEditingController scoreController;
  final FocusNode scoreFocusNode;
  final TextEditingController scoreReasonController;
  final FocusNode scoreReasonFocusNode;

  // Tone is client behaviour (colour meaning), not taxonomy: the chip
  // label is the served measurement-band label (band.labelFor), and
  // PASS/ADVISORY/FAIL are legacy aliases of the served result codes.
  TorqueStatusTone _bandTone(String resultCode) {
    return switch (resultCode) {
      // gate-allow: behaviour - tone only; label is the served band label.
      'NO_ISSUE_OBSERVED' || 'PASS' => TorqueStatusTone.done,
      // gate-allow: behaviour - tone only; label is the served band label.
      'ATTENTION_RECOMMENDED' || 'ADVISORY' => TorqueStatusTone.pending,
      // gate-allow: behaviour - tone only; label is the served band label.
      'DEFECT_FOUND' || 'FAIL' => TorqueStatusTone.blocked,
      _ => TorqueStatusTone.neutral,
    };
  }

  /// Stable widget key: the legacy synthetic field keeps the pre-T-07 keys
  /// (`item-measurement-single` / `item-measurement-<index>`) so existing
  /// flows and goldens stay untouched; every other field names itself.
  String _fieldKey(MeasurementField field, String? index, bool multiple) {
    if (!multiple && field.source == null) {
      return 'item-measurement-${index ?? 'single'}';
    }
    return 'item-measurement-${field.fieldCode}-${index ?? 'single'}';
  }

  String? _inputErrorCopy(UiStrings t, MeasurementInputError error) {
    return switch (error) {
      MeasurementInputError.none => null,
      MeasurementInputError.invalid => t(TechnicianKeys.technicianEnterReading),
      MeasurementInputError.tooManyDecimals =>
        '${t(TechnicianKeys.decimalPlaces)} ≤ $measurementStorageScale',
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final c = controller;
    final specs = c.item.executableMeasurementFields;
    final multiple = specs.length > 1;
    final fields = <Widget>[];

    for (final spec in specs) {
      final unit = spec.unitCode;
      final decimals = spec.decimalPlaces;
      for (final index in c.measurementIndexes) {
        final value = c.measurementsByField[spec.fieldCode]?[index];
        final band = value == null
            ? null
            : c.item.bandForValue(value, fieldCode: spec.fieldCode);
        final serverError = value != null && band != null
            ? c.fieldErrors['MEASUREMENT']?.messageFor(language)
            : null;
        final inputError =
            c.measurementErrors[spec.fieldCode]?[index] ??
            MeasurementInputError.none;
        final label = multiple || spec.source != null
            ? '${spec.source?.labelFor(language) ?? t(TechnicianKeys.technicianMeasurement)}'
                  '${index == null ? '' : ' · $index'}'
            : index == null
            ? (unit ?? t(TechnicianKeys.technicianMeasurement))
            : '${unit ?? t(TechnicianKeys.technicianMeasurement)} · $index';
        final helper = <String>[
          if (unit != null && (index != null || spec.source != null)) unit,
          if (decimals != null) '$decimals ${t(TechnicianKeys.decimalPlaces)}',
        ].join(' · ');
        final hasBands = c.item.measurementBands.any(
          (band) => band.fieldCode == spec.fieldCode,
        );
        fields.add(
          TorqueField(
            key: ValueKey<String>(_fieldKey(spec, index, multiple)),
            label: label,
            controller: measurementControllerFor(spec, index),
            focusNode: measurementFocusFor(spec, index),
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            hint: hasBands ? t(TechnicianKeys.technicianEnterReading) : null,
            helperText: helper.isEmpty ? null : helper,
            enabled: enabled,
            errorText:
                showValidation &&
                    c.measurementRequired &&
                    value == null &&
                    inputError == MeasurementInputError.none
                ? (c.item.measurementBands.isNotEmpty
                      ? t(TechnicianKeys.technicianEnterReading)
                      : t(TechnicianKeys.technicianMeasurementRequired))
                : _inputErrorCopy(t, inputError) ?? serverError,
          ),
        );
        if (band != null) {
          fields.add(const SizedBox(height: TorqueTokens.s4));
          fields.add(
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TorqueStatusChip(
                label: band.labelFor(language),
                tone: _bandTone(band.resultCode),
              ),
            ),
          );
          final range = formatBandRange(band, decimals);
          if (range.isNotEmpty) {
            fields.add(const SizedBox(height: TorqueTokens.s4));
            fields.add(
              Text(
                range,
                // Numeric range stays LTR inside RTL layouts.
                textDirection: TextDirection.ltr,
                style: type.meta.copyWith(color: TorquePalette.ink2),
              ),
            );
          }
        }
        fields.add(const SizedBox(height: TorqueTokens.s12));
      }
    }

    final scoreBand = c.selectedScoreBand;
    if (scoreBand != null) {
      fields.add(
        TorqueField(
          key: const Key('item-score-field'),
          label: t(TechnicianKeys.technicianItemScore),
          controller: scoreController,
          focusNode: scoreFocusNode,
          keyboardType: TextInputType.number,
          enabled: enabled,
          helperText: t(TechnicianKeys.technicianScoreHint, {
            'min': scoreBand.minScore,
            'max': scoreBand.maxScore,
          }),
          errorText: c.scoreMissing
              ? t(TechnicianKeys.requiredField)
              : !c.scoreValid
              ? t(TechnicianKeys.technicianScoreOutOfRange, {
                  'min': scoreBand.minScore,
                  'max': scoreBand.maxScore,
                })
              : c.fieldErrors['score']?.messageFor(language),
        ),
      );
      fields.add(const SizedBox(height: TorqueTokens.s12));
    }

    // TCH-01: a score that differs from the resolved suggestion is a manual
    // override - the server requires a reason, so ask for it inline and
    // block the save until it is entered.
    if (c.scoreIsOverride) {
      fields.add(
        TorqueField(
          key: const Key('item-score-override-reason-field'),
          label: t(TechnicianKeys.technicianScoreOverride),
          controller: scoreReasonController,
          focusNode: scoreReasonFocusNode,
          enabled: enabled,
          helperText: t(TechnicianKeys.commonReasonRequired),
          errorText: showValidation && c.scoreOverrideReasonMissing
              ? t(TechnicianKeys.commonReasonRequired)
              : null,
        ),
      );
      fields.add(const SizedBox(height: TorqueTokens.s12));
    }

    if (fields.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(title: t(TechnicianKeys.technicianMeasurement)),
        const SizedBox(height: TorqueTokens.s12),
        ...fields.take(fields.length - 1),
      ],
    );
  }
}

/// Inline prompt to mark (or re-mark) a defect photo (legacy keys).
class ItemMarkPrompt extends StatelessWidget {
  const ItemMarkPrompt({
    required this.marked,
    required this.onMark,
    this.markCandidatePresent = false,
    super.key,
  });

  final bool marked;
  final VoidCallback onMark;
  final bool markCandidatePresent;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final action = TorqueButton(
      key: Key(marked ? 'item-mark-redo' : 'item-mark-damage'),
      label: marked
          ? t(TechnicianKeys.technicianMarkPhotoRedo)
          : t(TechnicianKeys.technicianMarkPhotoAction),
      variant: TorqueButtonVariant.tonal,
      onPressed: onMark,
    );
    final textColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          marked
              ? t(TechnicianKeys.technicianMarkPhotoDone)
              : t(TechnicianKeys.technicianMarkPhotoTitle),
          style: type.bodySm.copyWith(fontWeight: FontWeight.w700),
        ),
        if (!marked) ...[
          const SizedBox(height: TorqueTokens.s4),
          Text(
            t(TechnicianKeys.technicianMarkPhotoHint),
            style: type.meta.copyWith(color: TorquePalette.ink2),
          ),
        ],
      ],
    );
    final icon = Icon(
      marked ? Icons.check_circle_outline : Icons.add_photo_alternate_outlined,
      size: 20,
      color: marked ? TorquePalette.done : TorquePalette.danger,
    );
    return TorqueSurface(
      key: const Key('item-mark-prompt'),
      padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
      child: highScale
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    icon,
                    const SizedBox(width: TorqueTokens.s12),
                    Expanded(child: textColumn),
                  ],
                ),
                const SizedBox(height: TorqueTokens.s8),
                action,
              ],
            )
          : Row(
              children: [
                icon,
                const SizedBox(width: TorqueTokens.s12),
                Expanded(child: textColumn),
                const SizedBox(width: TorqueTokens.s8),
                action,
              ],
            ),
    );
  }
}
