import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// One outbox operation row (T6): type icon, human type title, served
/// identity subtitle (vehicle · item label — never an internal id),
/// state chip, and the engine-supported row actions (retry for
/// failed, cancel for queued evidence). Whole-row tap opens the item
/// where the operation carries one.
class SyncOpRowData {
  const SyncOpRowData({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.stateLabel,
    required this.stateTone,
    this.metaLabel,
    this.failedReason,
    this.onTap,
    this.onRetry,
    this.retryLabel,
    this.onCancel,
    this.cancelTooltip,
  });

  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
  final String stateLabel;
  final TorqueStatusTone stateTone;

  /// Muted meta (clock time / age) shown beside the state chip.
  final String? metaLabel;
  final String? failedReason;
  final VoidCallback? onTap;
  final VoidCallback? onRetry;
  final String? retryLabel;
  final VoidCallback? onCancel;
  final String? cancelTooltip;
}

class SyncOpRow extends StatelessWidget {
  const SyncOpRow({required this.row, super.key});

  final SyncOpRowData row;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final failed = row.failedReason != null;
    final content = Container(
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
              color: failed ? TorquePalette.dangerSoft : TorquePalette.sunken,
              borderRadius: BorderRadius.circular(TorqueTokens.radiusField),
            ),
            child: Icon(
              row.icon,
              size: 20,
              color: failed ? TorquePalette.danger : TorquePalette.muted,
            ),
          ),
          const SizedBox(width: TorqueTokens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(row.title, style: type.cardTitle, maxLines: 2),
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
                      label: row.stateLabel,
                      tone: row.stateTone,
                    ),
                    if ((row.metaLabel ?? '').trim().isNotEmpty)
                      Text(
                        row.metaLabel!.trim(),
                        style: type.meta
                            .copyWith(color: TorquePalette.muted)
                            .tabular(),
                      ),
                  ],
                ),
                if (failed) ...[
                  const SizedBox(height: TorqueTokens.s8),
                  Text(
                    row.failedReason!,
                    style: type.bodySm.copyWith(color: TorquePalette.danger),
                    maxLines: 2,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: TorqueTokens.s8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (row.onTap != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    rtl ? Icons.chevron_left : Icons.chevron_right,
                    size: 20,
                    color: TorquePalette.muted,
                  ),
                ),
              if (row.onRetry != null && row.retryLabel != null)
                Semantics(
                  button: true,
                  label: row.retryLabel,
                  child: InkWell(
                    key: ValueKey<String>('sync-op-retry-${row.id}'),
                    onTap: row.onRetry,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: TorqueTokens.s12,
                      ),
                      child: Text(
                        row.retryLabel!,
                        style: type.body.copyWith(
                          color: TorquePalette.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              if (row.onCancel != null)
                TorqueIconButton(
                  key: ValueKey<String>('sync-op-cancel-${row.id}'),
                  icon: Icons.delete_outline,
                  tooltip: row.cancelTooltip,
                  color: TorquePalette.danger,
                  onPressed: row.onCancel,
                ),
            ],
          ),
        ],
      ),
    );
    return Material(
      color: TorquePalette.transparent,
      key: ValueKey<String>('sync-op-row-${row.id}'),
      child: row.onTap == null
          ? content
          : InkWell(onTap: row.onTap, child: content),
    );
  }
}
