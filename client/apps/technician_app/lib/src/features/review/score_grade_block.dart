import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// The one score/grade presentation (T5, fixes legacy D4).
///
/// The score number and the grade code render exactly as served —
/// tabular numerals, the grade code verbatim (trimmed only). No grade
/// is ever computed and no band is ever derived client-side. A null
/// score renders no number; a missing grade code renders the muted
/// "Not graded" chip. Summary and completed mount this same widget,
/// so the same fixture renders identically on both screens.
class ScoreGradeBlock extends StatelessWidget {
  const ScoreGradeBlock({
    required this.score,
    required this.gradeCode,
    required this.label,
    required this.notGradedLabel,
    super.key,
  });

  final int? score;
  final String? gradeCode;

  /// Localized grade caption (eyebrow above the values).
  final String label;

  /// Localized "Not graded" copy for the muted chip.
  final String notGradedLabel;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final grade = (gradeCode ?? '').trim();
    return TorqueSurface(
      padding: const EdgeInsets.all(TorqueTokens.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // T6 A2: one eyebrow treatment on both screens — the
          // micro-label recipe uppercases at render time.
          Text(label.toUpperCase(), style: type.eyebrow),
          const SizedBox(height: TorqueTokens.s8),
          Wrap(
            spacing: TorqueTokens.s20,
            runSpacing: TorqueTokens.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (score != null)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '$score',
                    style: type.display
                        .copyWith(fontSize: 48, height: 52 / 48)
                        .tabular(),
                  ),
                ),
              if (grade.isNotEmpty)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(grade, style: type.display.tabular()),
                )
              else
                TorqueStatusChip(
                  key: const Key('score-grade-not-graded'),
                  label: notGradedLabel,
                  tone: TorqueStatusTone.neutral,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tabular "done of total items" line rendered under the score block
/// on both the summary and the completed screens.
class ScoreItemsLine extends StatelessWidget {
  const ScoreItemsLine({required this.label, super.key});

  /// Already-localized, already-substituted progress label.
  final String label;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return TorqueLiveCounter(
      label: label,
      value: '',
      child: Text(
        label,
        style: type.meta
            .copyWith(color: TorquePalette.ink, fontWeight: FontWeight.w600)
            .tabular(),
      ),
    );
  }
}
