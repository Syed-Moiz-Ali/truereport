import 'package:flutter/material.dart';
import 'package:technician_app/src/features/sync/item_sync_badge.dart';
import 'package:technician_app/src/features/sync/item_sync_state.dart';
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
    this.syncState,
    this.blockedLabel = '',
    this.blockedReason,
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

  /// Local outbox state of this item (T-04), null when nothing is queued.
  final ItemSyncState? syncState;

  /// T-10: localized `blocked` chip label, '' when not blocked. Rendered in
  /// the row body because the trailing slot is too narrow for it.
  final String blockedLabel;

  /// T-10: why this item is blocked (prerequisite stage name or the recorded
  /// block reason), null when not blocked. Only set on staged checklists.
  final String? blockedReason;
}

/// Checklist item row on the shared [TorqueAgendaRow] compact variant
/// (T3.1 density): 40px leading column (index 24 + status dot 12, no
/// image slot), 14/20 semibold title max 2 lines, trailing horizontal
/// group [chip][chevron] in 72px. Untouched rows keep the hollow dot
/// and the chevron alone. Whole row tappable unless [onTap] is null
/// (read-only boards).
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
    final type = context.torque.type;
    final chipLabel = item.statusLabel.isNotEmpty
        ? item.statusLabel
        : (item.current ? nextLabel : null);
    return TorqueAgendaRow(
      compact: true,
      minHeight: 72,
      leadingLabel: '${item.index}',
      image: Container(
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
      title: item.title,
      secondary: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: TorqueTokens.s8,
            runSpacing: TorqueTokens.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (item.blockedLabel.isNotEmpty)
                TorqueStatusChip(
                  label: item.blockedLabel,
                  tone: TorqueStatusTone.blocked,
                ),
              if (item.safetyCritical)
                Semantics(
                  label: item.safetyLabel,
                  child: const Icon(
                    Icons.warning_amber_outlined,
                    size: 14,
                    color: TorquePalette.danger,
                  ),
                ),
              if (item.syncState != null)
                ItemSyncBadge(state: item.syncState!, compact: true),
            ],
          ),
          // T-10: blocked rows carry their reason (prerequisite stage or the
          // recorded block) - never a silent blocked chip.
          if (item.blockedReason != null) ...[
            const SizedBox(height: TorqueTokens.s4),
            Text(
              item.blockedReason!,
              style: type.meta.copyWith(color: TorquePalette.danger),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
      trailing: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (chipLabel != null && chipLabel.isNotEmpty) ...[
            Flexible(
              child: TorqueStatusChip(label: chipLabel, tone: item.chipTone),
            ),
            if (onTap != null) const SizedBox(width: TorqueTokens.s4),
          ],
          if (onTap != null)
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: TorquePalette.muted,
            ),
        ],
      ),
      onTap: onTap,
    );
  }
}
