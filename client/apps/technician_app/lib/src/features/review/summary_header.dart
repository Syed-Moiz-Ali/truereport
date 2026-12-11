import 'package:flutter/material.dart';
import 'package:technician_app/src/features/jobs/bay_job_tile.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Summary screen frame (T5): canvas scaffold, header on top, body
/// expanded, optional pinned footer below.
class SummaryFrame extends StatelessWidget {
  const SummaryFrame({
    required this.header,
    required this.body,
    this.footer,
    super.key,
  });

  final Widget header;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: Column(
        children: [
          header,
          Expanded(child: body),
          ?footer,
        ],
      ),
    );
  }
}

/// Summary header (T5): 48px back, vehicle at 17/22, plate pill, and
/// the muted job-reference/customer meta line. Content is capped at
/// 1120 from the tablet breakpoint up, matching the job board.
class SummaryHeader extends StatelessWidget {
  const SummaryHeader({
    required this.vehicle,
    required this.plate,
    required this.meta,
    required this.leading,
    super.key,
  });

  static const double maxWidth = 1120;

  final String vehicle;
  final String plate;

  /// Muted line under the vehicle (job reference · customer).
  final String meta;

  final Widget leading;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final width = MediaQuery.sizeOf(context).width;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;
    final metaText = meta.trim();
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
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                hPad,
                TorqueTokens.s12,
                hPad,
                TorqueTokens.s12,
              ),
              child: Row(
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
                        if (plate.trim().isNotEmpty || metaText.isNotEmpty)
                          if (highScale) ...[
                            if (plate.trim().isNotEmpty)
                              BayPlatePill(text: plate.trim()),
                            if (plate.trim().isNotEmpty && metaText.isNotEmpty)
                              const SizedBox(height: TorqueTokens.s4),
                            if (metaText.isNotEmpty)
                              Text(
                                metaText,
                                style: type.meta.copyWith(
                                  color: TorquePalette.muted,
                                ),
                                maxLines: 2,
                              ),
                          ] else
                            Row(
                              children: [
                                if (plate.trim().isNotEmpty) ...[
                                  BayPlatePill(text: plate.trim()),
                                  const SizedBox(width: TorqueTokens.s8),
                                ],
                                if (metaText.isNotEmpty)
                                  Flexible(
                                    child: Text(
                                      metaText,
                                      style: type.meta.copyWith(
                                        color: TorquePalette.muted,
                                      ),
                                      maxLines: 2,
                                    ),
                                  ),
                              ],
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
