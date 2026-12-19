import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// T-10: one blocked line - the `blocked` chip followed by the prerequisite
/// stage name and/or the recorded block reason. Shared by the stage header
/// and the stage tiles so the state reads the same everywhere.
class StageBlockedLine extends StatelessWidget {
  const StageBlockedLine({
    this.prerequisiteTitle,
    this.reason,
    this.maxLines = 2,
    super.key,
  });

  final String? prerequisiteTitle;
  final String? reason;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final reasonText = reason?.trim() ?? '';
    final parts = <String>[
      if ((prerequisiteTitle ?? '').trim().isNotEmpty)
        prerequisiteTitle!.trim(),
      if (reasonText.isNotEmpty && reasonText != prerequisiteTitle) reasonText,
    ];
    return Wrap(
      spacing: TorqueTokens.s8,
      runSpacing: TorqueTokens.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TorqueStatusChip(
          label: t(TechnicianKeys.blocked),
          tone: TorqueStatusTone.blocked,
        ),
        if (parts.isNotEmpty)
          Text(
            parts.join(' · '),
            style: type.meta.copyWith(color: TorquePalette.danger),
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    );
  }
}
