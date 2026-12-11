import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Immutable checklist item summary rendered as a [JobItemRow].
class JobBoardItem {
  const JobBoardItem({
    required this.itemCode,
    required this.index,
    required this.title,
    required this.chipTone,
    required this.dotColor,
    required this.hollow,
    this.statusLabel = '',
    this.current = false,
    this.safetyCritical = false,
    this.safetyLabel = '',
  });

  final String itemCode;
  final int index;
  final String title;

  /// Chip tone for the served result (or pending for the NEXT badge).
  final TorqueStatusTone chipTone;
  final Color dotColor;
  final bool hollow;

  /// Served result label ('' when unanswered).
  final String statusLabel;
  final bool current;
  final bool safetyCritical;

  /// Localized semantics label for the safety icon ('' when not critical).
  final String safetyLabel;
}

/// Checklist item row on the shared [TorqueAgendaRow]: index leading
/// column, result dot in the photo slot, title, result/safety secondary
/// line, trailing result chip over chevron. Whole row tappable unless
/// [onTap] is null (read-only boards).
class JobItemRow extends StatelessWidget {
  const JobItemRow({
    required this.item,
    required this.nextLabel,
    required this.onTap,
    super.key,
  });

  final JobBoardItem item;

  /// Badge text for the current (next unanswered) row, e.g. "NEXT".
  final String nextLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final chipLabel = item.statusLabel.isNotEmpty
        ? item.statusLabel
        : (item.current ? nextLabel : null);
    return TorqueAgendaRow(
      leadingLabel: '${item.index}',
      image: SizedBox(
        width: 52,
        height: 52,
        child: Center(
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: item.hollow ? TorquePalette.transparent : item.dotColor,
              border: item.hollow
                  ? Border.all(color: item.dotColor, width: 2)
                  : null,
            ),
          ),
        ),
      ),
      title: item.title,
      secondary: Wrap(
        spacing: TorqueTokens.s8,
        runSpacing: TorqueTokens.s4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (item.safetyCritical)
            Semantics(
              label: item.safetyLabel,
              child: const Icon(
                Icons.warning_amber_outlined,
                size: 14,
                color: TorquePalette.danger,
              ),
            ),
        ],
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (chipLabel != null && chipLabel.isNotEmpty)
            TorqueStatusChip(label: chipLabel, tone: item.chipTone),
          if (onTap != null) ...[
            if (chipLabel != null && chipLabel.isNotEmpty)
              const SizedBox(height: TorqueTokens.s4),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: TorquePalette.muted,
            ),
          ],
        ],
      ),
      onTap: onTap,
    );
  }
}
