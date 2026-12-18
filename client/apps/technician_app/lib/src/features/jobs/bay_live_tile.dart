import 'package:flutter/material.dart';
import 'package:technician_app/src/features/sync/item_sync_badge.dart';
import 'package:technician_app/src/features/sync/item_sync_state.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'bay_job_tile.dart';

/// Data for the LIVE card (the one job in progress / next up).
class BayLiveCarData {
  const BayLiveCarData({
    required this.id,
    required this.statusLabel,
    required this.isLive,
    required this.time,
    required this.vehicle,
    required this.plate,
    required this.customer,
    required this.jobRef,
    required this.done,
    required this.total,
    required this.progressText,
    required this.actionLabel,
    required this.openJobLabel,
    this.syncState,
    this.startedMeta,
  });

  final String id;
  final String statusLabel;
  final bool isLive;
  final String time;
  final String vehicle;
  final String plate;
  final String customer;
  final String jobRef;
  final int done;
  final int total;
  final String progressText;
  final String actionLabel;
  final String openJobLabel;

  /// Local outbox state of this job (T-04), null when nothing is queued.
  final ItemSyncState? syncState;

  /// Pre-localized "Started HH:mm" meta line, or null when not started.
  final String? startedMeta;
}

/// The LIVE hero card: 96px vehicle photo, status chip, vehicle identity,
/// segmented progress, and the single filled primary in the thumb zone
/// (whole card also tappable, ghost "Open job" beside it). At >=768 the
/// card splits: identity+progress left (flex), a 360-wide action column
/// right (primary capped at 360, ghost beneath, started meta) — never a
/// full-width 1100px button.
class BayLiveTile extends StatelessWidget {
  const BayLiveTile({required this.data, required this.onOpen, super.key});

  final BayLiveCarData data;
  final VoidCallback onOpen;

  Widget _identityRow(BuildContext context) {
    final type = context.torque.type;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TorqueVehicleImage(size: 96),
        const SizedBox(width: TorqueTokens.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  TorqueStatusChip(
                    label: data.statusLabel,
                    tone: data.isLive
                        ? TorqueStatusTone.active
                        : TorqueStatusTone.pending,
                  ),
                  const SizedBox(width: TorqueTokens.s8),
                  Text(data.time, style: type.meta.tabular()),
                ],
              ),
              const SizedBox(height: TorqueTokens.s8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  data.vehicle,
                  style: type.section.copyWith(fontSize: 17, height: 22 / 17),
                  maxLines: 2,
                ),
              ),
              const SizedBox(height: TorqueTokens.s8),
              Wrap(
                spacing: TorqueTokens.s8,
                runSpacing: TorqueTokens.s4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  BayPlatePill(text: data.plate),
                  Text(
                    data.customer,
                    style: type.meta.copyWith(color: TorquePalette.muted),
                    maxLines: 1,
                  ),
                  Text(data.jobRef, style: type.meta.tabular()),
                  if (data.syncState != null)
                    ItemSyncBadge(state: data.syncState!, compact: true),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _progressRow(BuildContext context) {
    final type = context.torque.type;
    return Row(
      children: [
        Expanded(
          child: TorqueProgress(
            value: data.total == 0 ? 0 : data.done / data.total,
            segments: true,
            done: data.isLive,
          ),
        ),
        const SizedBox(width: TorqueTokens.s12),
        TorqueLiveCounter(
          label: data.progressText,
          value: '',
          child: Text(data.progressText, style: type.meta.tabular()),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final wide = MediaQuery.sizeOf(context).width >= TorqueTokens.bpTablet;
    final started = data.startedMeta == null
        ? null
        : Text(
            data.startedMeta!,
            style: type.meta.copyWith(color: TorquePalette.muted).tabular(),
            maxLines: 1,
          );

    return TorqueSurface(
      key: const Key('bay_live_tile'),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(TorqueTokens.s20),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _identityRow(context),
                          const SizedBox(height: TorqueTokens.s16),
                          _progressRow(context),
                        ],
                      ),
                    ),
                    const SizedBox(width: TorqueTokens.s20),
                    SizedBox(
                      width: 360,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TorqueButton(
                            label: data.actionLabel,
                            expand: true,
                            onPressed: onOpen,
                          ),
                          const SizedBox(height: TorqueTokens.s12),
                          TorqueButton(
                            label: data.openJobLabel,
                            variant: TorqueButtonVariant.ghost,
                            expand: true,
                            onPressed: onOpen,
                          ),
                          if (started != null) ...[
                            const SizedBox(height: TorqueTokens.s16),
                            started,
                          ],
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _identityRow(context),
                    const SizedBox(height: TorqueTokens.s16),
                    _progressRow(context),
                    const SizedBox(height: TorqueTokens.s16),
                    Row(
                      children: [
                        Expanded(
                          child: TorqueButton(
                            label: data.actionLabel,
                            expand: true,
                            onPressed: onOpen,
                          ),
                        ),
                        const SizedBox(width: TorqueTokens.s12),
                        TorqueButton(
                          label: data.openJobLabel,
                          variant: TorqueButtonVariant.ghost,
                          onPressed: onOpen,
                        ),
                      ],
                    ),
                    if (started != null) ...[
                      const SizedBox(height: TorqueTokens.s12),
                      started,
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
