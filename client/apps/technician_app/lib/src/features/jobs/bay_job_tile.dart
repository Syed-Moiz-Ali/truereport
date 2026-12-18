import 'package:flutter/material.dart';
import 'package:technician_app/src/features/sync/item_sync_state.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Data for one agenda row / done row.
class BayCompactCarData {
  const BayCompactCarData({
    required this.id,
    required this.time,
    required this.vehicle,
    required this.plate,
    required this.customer,
    required this.statusLabel,
    required this.statusTone,
    required this.progressText,
    this.syncState,
  });

  final String id;
  final String time;
  final String vehicle;
  final String plate;
  final String customer;
  final String statusLabel;
  final TorqueStatusTone statusTone;
  final String progressText;

  /// Local outbox state of this job (T-04), null when nothing is queued.
  final ItemSyncState? syncState;
}

/// Plate pill: sunken plate with tabular plate text.
class BayPlatePill extends StatelessWidget {
  const BayPlatePill({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TorqueTokens.s8,
        vertical: TorqueTokens.s4,
      ),
      decoration: BoxDecoration(
        color: TorquePalette.sunken,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusPlate),
        border: Border.all(color: TorquePalette.border),
      ),
      // Scale down (never clip) when a bounded column is narrower than
      // the plate at high text scales — the identifier stays complete.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: type.meta
              .copyWith(color: TorquePalette.ink, fontWeight: FontWeight.w700)
              .tabular(),
          maxLines: 1,
          softWrap: false,
        ),
      ),
    );
  }
}

/// Done-today row: 60px glove row with green done chip and time.
class BayDoneRow extends StatelessWidget {
  const BayDoneRow({required this.data, required this.onTap, super.key});

  final BayCompactCarData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Material(
      color: TorquePalette.surface,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TorqueTokens.rowHeight),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: TorqueTokens.s16,
              vertical: TorqueTokens.s8,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_outline,
                  size: 22,
                  color: TorquePalette.done,
                ),
                const SizedBox(width: TorqueTokens.s12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(data.vehicle, style: type.section, maxLines: 1),
                      Text(data.plate, style: type.meta.tabular(), maxLines: 1),
                    ],
                  ),
                ),
                Text(data.time, style: type.meta.tabular()),
                const SizedBox(width: TorqueTokens.s8),
                TorqueStatusChip(
                  label: data.statusLabel,
                  tone: TorqueStatusTone.done,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Done-today rows stacked in one card surface with hairline separators.
class BayDoneList extends StatelessWidget {
  const BayDoneList({required this.cars, required this.onOpenJob, super.key});

  final List<BayCompactCarData> cars;
  final ValueChanged<String> onOpenJob;

  @override
  Widget build(BuildContext context) {
    return TorqueSurface(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < cars.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: TorquePalette.border,
              ),
            BayDoneRow(
              key: Key('bay_done_${cars[i].id}'),
              data: cars[i],
              onTap: () => onOpenJob(cars[i].id),
            ),
          ],
        ],
      ),
    );
  }
}
