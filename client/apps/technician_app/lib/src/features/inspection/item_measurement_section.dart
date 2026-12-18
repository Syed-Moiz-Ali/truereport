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
            // Served name/unit as the field label (the section header
            // carries the generic "Measurement" title).
            label: index == null
                ? (c.measurementUnit ?? t(TechnicianKeys.technicianMeasurement))
                : '${c.measurementUnit ?? t(TechnicianKeys.technicianMeasurement)} · $index',
            controller: measurementControllerFor(index),
            focusNode: measurementFocusFor(index),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            hint: c.item.measurementBands.isNotEmpty
                ? t(TechnicianKeys.technicianEnterReading)
                : null,
            helperText: index == null ? null : c.measurementUnit,
            enabled: enabled,
            errorText: showValidation && c.measurementRequired && value == null
                ? (c.item.measurementBands.isNotEmpty
                      ? t(TechnicianKeys.technicianEnterReading)
                      : t(TechnicianKeys.technicianMeasurementRequired))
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
