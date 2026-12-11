import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';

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

/// Measurement section (T4): numeric input per index with unit helper,
/// live band chip per evaluated value (pass/fail per band, no invented
/// bounds), and the score field when a score band exists for the
/// selected result. Ported 1:1 from the legacy measurement zone.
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
    super.key,
  });

  final ItemAssessmentController controller;
  final String language;
  final bool showValidation;
  final bool enabled;
  final TextEditingController Function(String? index) measurementControllerFor;
  final FocusNode? Function(String? index) measurementFocusFor;
  final TextEditingController scoreController;
  final FocusNode scoreFocusNode;

  TorqueStatusTone _bandTone(String resultCode) {
    return switch (resultCode) {
      'NO_ISSUE_OBSERVED' || 'PASS' => TorqueStatusTone.done,
      'ATTENTION_RECOMMENDED' || 'ADVISORY' => TorqueStatusTone.pending,
      'DEFECT_FOUND' || 'FAIL' => TorqueStatusTone.blocked,
      _ => TorqueStatusTone.neutral,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final c = controller;
    final fields = <Widget>[];

    if (c.item.measurementUnit != null || c.item.measurementBands.isNotEmpty) {
      for (final index in c.measurementIndexes) {
        final value = c.measurements[index];
        final band = value == null ? null : c.item.bandForValue(value);
        final serverError = value != null && band != null
            ? c.fieldErrors['MEASUREMENT']?.messageFor(language)
            : null;
        fields.add(
          TorqueField(
            key: ValueKey<String>('item-measurement-${index ?? 'single'}'),
            label: index == null
                ? t(TechnicianKeys.technicianMeasurement)
                : '${t(TechnicianKeys.technicianMeasurement)} · $index',
            controller: measurementControllerFor(index),
            focusNode: measurementFocusFor(index),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            helperText: c.measurementUnit,
            enabled: enabled,
            errorText: showValidation && c.measurementRequired && value == null
                ? t(TechnicianKeys.technicianMeasurementRequired)
                : serverError,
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
          errorText: !c.scoreValid
              ? t(TechnicianKeys.technicianScoreOutOfRange, {
                  'min': scoreBand.minScore,
                  'max': scoreBand.maxScore,
                })
              : c.fieldErrors['score']?.messageFor(language),
        ),
      );
      fields.add(const SizedBox(height: TorqueTokens.s12));
    }

    if (fields.isEmpty) {
      return const SizedBox.shrink();
    }
    // No section header: the field labels already name the measurement
    // (a header would duplicate them).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [...fields.take(fields.length - 1)],
    );
  }
}
