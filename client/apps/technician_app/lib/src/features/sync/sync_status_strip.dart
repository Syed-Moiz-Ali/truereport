import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Status summary strip (T6): queued / failed / conflicts counts as
/// tabular stats. "Last synced" is intentionally absent — the store
/// exposes no such value, and the outbox never invents one.
class SyncStatusStrip extends StatelessWidget {
  const SyncStatusStrip({
    required this.queued,
    required this.failed,
    required this.conflicts,
    super.key,
  });

  final int queued;
  final int failed;
  final int conflicts;

  Widget _divider() =>
      Container(width: 1, height: 40, color: TorquePalette.border);

  Widget _rowDivider() =>
      const Divider(height: 1, thickness: 1, color: TorquePalette.border);

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    Widget stat({required String label, required int count}) =>
        TorqueLiveCounter(
          label: label,
          value: '$count',
          child: TorqueStat(label: label, value: '$count'),
        );
    final stats = <Widget>[
      stat(label: t(TechnicianKeys.technicianSyncStateQueued), count: queued),
      stat(label: t(TechnicianKeys.technicianSyncStateFailed), count: failed),
      stat(
        label: t(TechnicianKeys.technicianSyncConflictsLabel),
        count: conflicts,
      ),
    ];
    return TorqueSurface(
      key: const Key('sync-status-strip'),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: TorqueTokens.s16,
        vertical: TorqueTokens.s12,
      ),
      // At >130% scale the three stats stack so no label ever breaks
      // mid-word inside a third-width column.
      child: highScale
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                stats[0],
                const SizedBox(height: TorqueTokens.s12),
                _rowDivider(),
                const SizedBox(height: TorqueTokens.s12),
                stats[1],
                const SizedBox(height: TorqueTokens.s12),
                _rowDivider(),
                const SizedBox(height: TorqueTokens.s12),
                stats[2],
              ],
            )
          : Row(
              children: [
                Expanded(child: stats[0]),
                _divider(),
                Expanded(child: stats[1]),
                _divider(),
                Expanded(child: stats[2]),
              ],
            ),
    );
  }
}
