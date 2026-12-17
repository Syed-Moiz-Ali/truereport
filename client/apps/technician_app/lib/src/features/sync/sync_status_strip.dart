import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Status summary strip (T6): queued / failed / conflicts counts as
/// tabular stats. "Last synced" is intentionally absent — the store
/// exposes no such value, and the outbox never invents one.
///
/// JC-06 adds two retained-work counts additively: [rejected] creates the
/// server permanently refused (retried from the bay) and [held] operations
/// waiting on an unsynced local job. They render only when non-zero, so the
/// default strip is unchanged.
class SyncStatusStrip extends StatelessWidget {
  const SyncStatusStrip({
    required this.queued,
    required this.failed,
    required this.conflicts,
    this.rejected = 0,
    this.held = 0,
    super.key,
  });

  final int queued;
  final int failed;
  final int conflicts;
  final int rejected;
  final int held;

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
    final retained = <Widget>[
      if (rejected > 0)
        stat(label: t(TechnicianKeys.jobsRejected), count: rejected),
      if (held > 0) stat(label: t(TechnicianKeys.syncWaiting), count: held),
    ];

    Widget rowOf(List<Widget> items) => Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) _divider(),
          Expanded(child: items[i]),
        ],
      ],
    );

    Widget columnOf(List<Widget> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) ...[
            const SizedBox(height: TorqueTokens.s12),
            _rowDivider(),
            const SizedBox(height: TorqueTokens.s12),
          ],
          items[i],
        ],
      ],
    );

    return TorqueSurface(
      key: const Key('sync-status-strip'),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: TorqueTokens.s16,
        vertical: TorqueTokens.s12,
      ),
      // At >130% scale the stats stack so no label ever breaks mid-word
      // inside a third-width column.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          highScale ? columnOf(stats) : rowOf(stats),
          if (retained.isNotEmpty) ...[
            const SizedBox(height: TorqueTokens.s12),
            _rowDivider(),
            const SizedBox(height: TorqueTokens.s12),
            highScale ? columnOf(retained) : rowOf(retained),
          ],
        ],
      ),
    );
  }
}
