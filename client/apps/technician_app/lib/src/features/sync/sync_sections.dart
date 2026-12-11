import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'sync_ops_row.dart';

Widget _surfaceList(List<Widget> rows) {
  return TorqueSurface(
    padding: EdgeInsets.zero,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0)
            const Divider(
              height: 1,
              thickness: 1,
              color: TorquePalette.border,
              indent: TorqueTokens.s16,
              endIndent: TorqueTokens.s16,
            ),
          rows[i],
        ],
      ],
    ),
  );
}

/// One conflict row's served identity: vehicle title, plate · item
/// subtitle, detected-time meta. Never an internal id.
class SyncConflictRowData {
  const SyncConflictRowData({
    required this.id,
    required this.vehicle,
    required this.subtitle,
    required this.metaLabel,
    required this.onTap,
  });

  final String id;
  final String vehicle;
  final String subtitle;
  final String metaLabel;
  final VoidCallback onTap;
}

class _ConflictRow extends StatelessWidget {
  const _ConflictRow({required this.row});

  final SyncConflictRowData row;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: TorquePalette.transparent,
      child: InkWell(
        key: ValueKey<String>('sync-conflict-row-${row.id}'),
        onTap: row.onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: TorqueTokens.s16,
            vertical: TorqueTokens.s12,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: TorquePalette.dangerSoft,
                  borderRadius: BorderRadius.circular(TorqueTokens.radiusField),
                ),
                child: const Icon(
                  Icons.sync_problem_outlined,
                  size: 20,
                  color: TorquePalette.danger,
                ),
              ),
              const SizedBox(width: TorqueTokens.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(row.vehicle, style: type.cardTitle, maxLines: 2),
                    if (row.subtitle.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        row.subtitle.trim(),
                        style: type.meta.copyWith(color: TorquePalette.muted),
                        maxLines: 2,
                      ),
                    ],
                    const SizedBox(height: TorqueTokens.s8),
                    Wrap(
                      spacing: TorqueTokens.s8,
                      runSpacing: TorqueTokens.s4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TorqueStatusChip(
                          label: UiStrings.of(context)(
                            TechnicianKeys.technicianSyncConflictsLabel,
                          ),
                          tone: TorqueStatusTone.blocked,
                        ),
                        if (row.metaLabel.trim().isNotEmpty)
                          Text(
                            row.metaLabel.trim(),
                            style: type.meta
                                .copyWith(color: TorquePalette.muted)
                                .tabular(),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: TorqueTokens.s8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  rtl ? Icons.chevron_left : Icons.chevron_right,
                  size: 20,
                  color: TorquePalette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Conflicts section (danger): count + rows into conflict detail.
class SyncConflictsSection extends StatelessWidget {
  const SyncConflictsSection({required this.rows, super.key});

  final List<SyncConflictRowData> rows;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(
          title: t(TechnicianKeys.technicianSyncConflictsLabel),
          countText: '${rows.length}',
          countColor: TorquePalette.danger,
        ),
        const SizedBox(height: TorqueTokens.s12),
        _surfaceList([for (final row in rows) _ConflictRow(row: row)]),
      ],
    );
  }
}

/// Failed uploads (danger): per-row retry + "Retry all" in the header.
class SyncFailedSection extends StatelessWidget {
  const SyncFailedSection({
    required this.rows,
    required this.onRetryAll,
    super.key,
  });

  final List<SyncOpRowData> rows;
  final VoidCallback onRetryAll;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                t(TechnicianKeys.technicianSyncStateFailed),
                style: type.panelTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '${rows.length}',
              style: type.meta.tabular().copyWith(
                color: TorquePalette.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: TorqueTokens.s8),
            Semantics(
              button: true,
              label: t(TechnicianKeys.technicianSyncRetryAll),
              child: InkWell(
                key: const Key('sync-retry-all'),
                onTap: onRetryAll,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.center,
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: TorqueTokens.s8,
                  ),
                  child: Text(
                    t(TechnicianKeys.technicianSyncRetryAll),
                    style: type.body.copyWith(
                      color: TorquePalette.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: TorqueTokens.s12),
        _surfaceList([for (final row in rows) SyncOpRow(row: row)]),
      ],
    );
  }
}

/// Queued operations (amber): type, served identity, age; cancel only
/// where the engine supports it safely (evidence blobs).
class SyncQueuedSection extends StatelessWidget {
  const SyncQueuedSection({required this.rows, super.key});

  final List<SyncOpRowData> rows;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(
          title: t(TechnicianKeys.technicianSyncStateQueued),
          countText: '${rows.length}',
          countColor: TorquePalette.warning,
        ),
        const SizedBox(height: TorqueTokens.s12),
        _surfaceList([for (final row in rows) SyncOpRow(row: row)]),
      ],
    );
  }
}
