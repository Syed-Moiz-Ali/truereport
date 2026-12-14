import 'package:flutter/material.dart';
import 'package:technician_app/src/features/jobs/bay_job_tile.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Job board header (96px area): back, vehicle + plate + meta, trailing
/// actions (photo thumb / summary), then the segmented progress row with a
/// tabular "12 of 30" readout. Safe-area aware, no Material AppBar.
class JobHeader extends StatelessWidget {
  const JobHeader({
    required this.vehicle,
    required this.plate,
    required this.meta,
    required this.done,
    required this.total,
    required this.leading,
    this.trailingAction,
    this.progressSemanticLabel,
    super.key,
  });

  final String vehicle;
  final String plate;

  /// Muted meta line under the vehicle (customer · reference).
  final String meta;
  final int done;
  final int total;
  final Widget leading;
  final Widget? trailingAction;
  final String? progressSemanticLabel;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final width = MediaQuery.sizeOf(context).width;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(bottom: BorderSide(color: TorquePalette.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                hPad,
                TorqueTokens.s12,
                hPad,
                TorqueTokens.s12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      leading,
                      const SizedBox(width: TorqueTokens.s8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              vehicle,
                              // T3.1: title max 2 lines; shrinks to
                              // 13/18 when it must at high text scale.
                              style: highScale
                                  ? type.meta.copyWith(
                                      fontSize: 13,
                                      height: 18 / 13,
                                      fontWeight: FontWeight.w600,
                                      color: TorquePalette.ink,
                                    )
                                  : type.section.copyWith(
                                      fontSize: 17,
                                      height: 22 / 17,
                                    ),
                              maxLines: 2,
                            ),
                            const SizedBox(height: TorqueTokens.s4),
                            // At >130% scale the pill + meta stack so the
                            // plate never clips; otherwise one row with
                            // the meta ellipsising.
                            if (highScale) ...[
                              BayPlatePill(text: plate),
                              const SizedBox(height: TorqueTokens.s4),
                              Text(
                                meta,
                                style: type.meta.copyWith(
                                  color: TorquePalette.muted,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ] else
                              Row(
                                children: [
                                  BayPlatePill(text: plate),
                                  const SizedBox(width: TorqueTokens.s8),
                                  Flexible(
                                    child: Text(
                                      meta,
                                      style: type.meta.copyWith(
                                        color: TorquePalette.muted,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      if (trailingAction != null) ...[
                        const SizedBox(width: TorqueTokens.s8),
                        trailingAction!,
                      ],
                    ],
                  ),
                  const SizedBox(height: TorqueTokens.s12),
                  TorqueLiveCounter(
                    label: progressSemanticLabel ?? '$done/$total',
                    value: '',
                    child: Row(
                      children: [
                        Expanded(
                          child: TorqueProgress(
                            value: total == 0 ? 0 : done / total,
                            segments: true,
                            done: true,
                          ),
                        ),
                        const SizedBox(width: TorqueTokens.s12),
                        Text(
                          '$done/$total',
                          style: type.meta
                              .copyWith(
                                color: TorquePalette.ink2,
                                fontWeight: FontWeight.w600,
                              )
                              .tabular(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
