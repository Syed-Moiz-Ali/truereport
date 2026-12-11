import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'bay_job_tile.dart';

/// Data for the LIVE card (the one job in progress / next up).
class BayLiveCarData {
  const BayLiveCarData({
    required this.id,
    required this.statusLabel,
    required this.time,
    required this.vehicle,
    required this.plate,
    required this.customer,
    required this.jobRef,
    required this.done,
    required this.total,
    required this.progressText,
    required this.actionLabel,
  });

  final String id;
  final String statusLabel;
  final String time;
  final String vehicle;
  final String plate;
  final String customer;
  final String jobRef;
  final int done;
  final int total;
  final String progressText;
  final String actionLabel;
}

/// The LIVE card: vehicle, plate, tabular progress and the single primary
/// action inside the card, in the thumb zone.
class BayLiveTile extends StatelessWidget {
  const BayLiveTile({required this.data, required this.onOpen, super.key});

  final BayLiveCarData data;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final isLive = data.statusLabel == 'LIVE';
    return TorqueSurface(
      key: const Key('bay_live_tile'),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(TorqueTokens.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  TorquePill(
                    label: data.statusLabel,
                    tone: isLive
                        ? TorquePillTone.signal
                        : TorquePillTone.neutral,
                  ),
                  const SizedBox(width: TorqueTokens.s8),
                  Text(data.time, style: type.meta.tabular()),
                  const Spacer(),
                  Text(data.progressText, style: type.meta.tabular()),
                ],
              ),
              const SizedBox(height: TorqueTokens.s12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(data.vehicle, style: type.section),
              ),
              const SizedBox(height: TorqueTokens.s8),
              Wrap(
                spacing: TorqueTokens.s8,
                runSpacing: TorqueTokens.s8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  BayPlatePill(text: data.plate),
                  Text(
                    data.customer,
                    style: type.body.copyWith(color: TorquePalette.muted),
                  ),
                  Text(data.jobRef, style: type.meta.tabular()),
                ],
              ),
              const SizedBox(height: TorqueTokens.s16),
              TorqueProgress(
                value: data.total == 0 ? 0 : data.done / data.total,
                segments: true,
              ),
              const SizedBox(height: TorqueTokens.s16),
              TorqueButton(
                label: data.actionLabel,
                expand: true,
                onPressed: onOpen,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
