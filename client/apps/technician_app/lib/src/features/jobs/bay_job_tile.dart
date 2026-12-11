import 'package:flutter/material.dart';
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
  });

  final String id;
  final String time;
  final String vehicle;
  final String plate;
  final String customer;
  final String statusLabel;
  final TorqueStatusTone statusTone;
  final String progressText;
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
      child: Text(
        text,
        style: type.meta
            .copyWith(color: TorquePalette.ink, fontWeight: FontWeight.w700)
            .tabular(),
        maxLines: 1,
      ),
    );
  }
}
/// Agenda row (fixed 390 anatomy, T2.5.1): time column 56 wide, vehicle
/// photo 52, body line 1 = vehicle (15/20 semibold, max 2 lines) with the
/// status chip top-right, line 2 = plate pill + customer (max 2 lines,
/// wraps — never clipped), chevron centred. Row min 88, padding 12.
class BayAgendaRow extends StatelessWidget {
  const BayAgendaRow({required this.data, required this.onTap, super.key});

  final BayCompactCarData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Material(
      color: TorquePalette.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 88),
          padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 56,
                child: Text(
                  data.time,
                  style: type.meta
                      .copyWith(
                        color: TorquePalette.ink2,
                        fontWeight: FontWeight.w600,
                      )
                      .tabular(),
                  maxLines: 1,
                ),
              ),
              const SizedBox(width: TorqueTokens.s12),
              const TorqueVehicleImage(size: 52),
              const SizedBox(width: TorqueTokens.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            data.vehicle,
                            style: type.cardTitle.copyWith(height: 20 / 15),
                            maxLines: 2,
                          ),
                        ),
                        const SizedBox(width: TorqueTokens.s8),
                        TorqueStatusChip(
                          label: data.statusLabel,
                          tone: data.statusTone,
                        ),
                      ],
                    ),
                    const SizedBox(height: TorqueTokens.s4),
                    Wrap(
                      spacing: TorqueTokens.s8,
                      runSpacing: TorqueTokens.s4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        BayPlatePill(text: data.plate),
                        Text(
                          data.customer,
                          style: type.meta.copyWith(
                            color: TorquePalette.muted,
                          ),
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: TorqueTokens.s4),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: TorquePalette.muted,
              ),
            ],
          ),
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
