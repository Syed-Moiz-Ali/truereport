import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/sync/item_sync_state.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Localized label for a per-item sync state. Reuses the frozen sync ARB
/// keys - no new copy is introduced by T-04.
String itemSyncLabel(UiStrings t, ItemSyncState state) => switch (state) {
  ItemSyncState.pending => t(TechnicianKeys.technicianSyncStateWaiting),
  ItemSyncState.syncing => t(TechnicianKeys.technicianSyncStateSyncing),
  ItemSyncState.failed => t(TechnicianKeys.technicianSyncStateFailed),
  ItemSyncState.rejected => t(TechnicianKeys.jobsRejected),
  ItemSyncState.conflict => t(TechnicianKeys.technicianSyncStateConflict),
};

IconData itemSyncIcon(ItemSyncState state) => switch (state) {
  ItemSyncState.pending => Icons.schedule,
  ItemSyncState.syncing => Icons.sync,
  ItemSyncState.failed => Icons.error_outline,
  ItemSyncState.rejected => Icons.block,
  ItemSyncState.conflict => Icons.warning_amber_rounded,
};

TorqueStatusTone itemSyncTone(ItemSyncState state) => switch (state) {
  ItemSyncState.pending => TorqueStatusTone.pending,
  ItemSyncState.syncing => TorqueStatusTone.active,
  ItemSyncState.failed ||
  ItemSyncState.rejected ||
  ItemSyncState.conflict => TorqueStatusTone.blocked,
};

Color itemSyncColor(ItemSyncState state) => switch (state) {
  ItemSyncState.pending => TorquePalette.muted,
  ItemSyncState.syncing => TorquePalette.accent,
  ItemSyncState.failed || ItemSyncState.rejected => TorquePalette.danger,
  ItemSyncState.conflict => TorquePalette.warning,
};

/// Compact local-sync indicator: an icon with a semantic label (rows) or a
/// status chip (sheet header). Never colour-only - the label carries the
/// meaning for screen readers and tooltips.
class ItemSyncBadge extends StatelessWidget {
  const ItemSyncBadge({required this.state, this.compact = false, super.key});

  final ItemSyncState state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final label = itemSyncLabel(UiStrings.of(context), state);
    if (!compact) {
      return TorqueStatusChip(label: label, tone: itemSyncTone(state));
    }
    return Tooltip(
      message: label,
      child: Semantics(
        container: true,
        label: label,
        child: Icon(itemSyncIcon(state), size: 14, color: itemSyncColor(state)),
      ),
    );
  }
}
