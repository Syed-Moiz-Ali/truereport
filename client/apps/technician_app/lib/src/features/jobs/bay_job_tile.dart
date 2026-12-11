import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Data for one compact job tile / done row.
class BayCompactCarData {
  const BayCompactCarData({
    required this.id,
    required this.time,
    required this.vehicle,
    required this.plate,
    required this.statusLabel,
    required this.statusTone,
    required this.progressText,
  });

  final String id;
  final String time;
  final String vehicle;
  final String plate;
  final String statusLabel;
  final TorquePillTone statusTone;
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

/// Grid tile for "Later today": whole tile tappable, status pill carries
/// the state (amber = needs you, green = done, neutral = scheduled).
class BayJobTile extends StatelessWidget {
  const BayJobTile({required this.data, required this.onTap, super.key});

  final BayCompactCarData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return TorqueSurface(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(data.time, style: type.meta.tabular()),
                  const Spacer(),
                  TorquePill(
                    label: data.statusLabel,
                    tone: data.statusTone,
                    showDot: false,
                  ),
                ],
              ),
              const SizedBox(height: TorqueTokens.s8),
              Text(data.vehicle, style: type.section, maxLines: 2),
              const SizedBox(height: TorqueTokens.s8),
              Wrap(
                spacing: TorqueTokens.s8,
                runSpacing: TorqueTokens.s4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  BayPlatePill(text: data.plate),
                  Text(data.progressText, style: type.meta.tabular()),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Done-today row: 60px glove row with green done pill and completed time.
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
                TorquePill(
                  label: data.statusLabel,
                  tone: TorquePillTone.done,
                  showDot: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
