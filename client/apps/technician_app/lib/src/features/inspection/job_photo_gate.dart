import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_state.dart';
import 'package:technician_app/src/features/inspection/evidence_state_widgets.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Non-blocking photo banner for the job board (T3): one warning row with
/// the capture action. Tapping Add opens the full capture gate
/// (VehiclePhotoGate, unchanged); the list stays usable underneath.
///
/// TCH-03/REC-11: while a cover waits in the offline queue the same row
/// reads as queued (info tone + shared state badge), never as missing.
class TorqueVehiclePhotoBanner extends ConsumerWidget {
  const TorqueVehiclePhotoBanner({
    required this.jobId,
    required this.onAdd,
    super.key,
  });

  final String jobId;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final local = ref.watch(vehicleCoverLocalProvider(jobId)).asData?.value;
    final queued = local != null && !local.isRejected;
    final background = queued
        ? TorquePalette.surfaceMuted
        : TorquePalette.warningSoft;
    final foreground = queued ? TorquePalette.ink2 : TorquePalette.warning;
    return Container(
      key: const Key('vehicle-photo-banner'),
      padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
      ),
      child: Row(
        children: [
          Icon(
            queued ? Icons.cloud_queue_outlined : Icons.photo_outlined,
            size: 20,
            color: foreground,
          ),
          const SizedBox(width: TorqueTokens.s8),
          Expanded(
            child: Text(
              queued
                  ? t(TechnicianKeys.technicianEvidenceQueued)
                  : t(TechnicianKeys.technicianJobPhotoMissing),
              maxLines: 3,
              style: type.bodySm.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (queued) ...[
            const SizedBox(width: TorqueTokens.s8),
            const EvidenceStateBadge(
              key: Key('vehicle-photo-banner-queued'),
              state: EvidenceState.captured,
            ),
          ] else if (onAdd != null) ...[
            const SizedBox(width: TorqueTokens.s8),
            TorqueButton(
              key: const Key('vehicle-photo-banner-add'),
              label: t(TechnicianKeys.technicianJobAddPhoto),
              variant: TorqueButtonVariant.tonal,
              onPressed: onAdd,
            ),
          ],
        ],
      ),
    );
  }
}

/// Header slot for the cover thumbnail (TCH-03/REC-11): the server photo, or
/// the locally kept queued/refused capture, or nothing when there is none.
/// Keeps the board's trailing action free of cover-state plumbing.
class VehicleCoverThumbSlot extends ConsumerWidget {
  const VehicleCoverThumbSlot({
    required this.jobId,
    required this.onRetake,
    super.key,
  });

  final String jobId;
  final VoidCallback onRetake;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = ref.watch(vehiclePhotoProvider(jobId)).asData?.value;
    final local = ref.watch(vehicleCoverLocalProvider(jobId)).asData?.value;
    if (photo == null && local == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: TorqueTokens.s8),
      child: TorqueVehiclePhotoThumb(jobId: jobId, onRetake: onRetake),
    );
  }
}

/// 56px header thumbnail of the served cover photo with a Retake tap
/// target (preserves the vehicle-photo-retake key/behaviour).
class TorqueVehiclePhotoThumb extends ConsumerWidget {
  const TorqueVehiclePhotoThumb({
    required this.jobId,
    required this.onRetake,
    this.thumbKey = const Key('vehicle-photo-retake'),
    super.key,
  });

  final String jobId;

  /// Null renders a static (non-interactive) thumbnail — e.g. the facts
  /// card on read-only boards.
  final VoidCallback? onRetake;

  /// Key for the tap target (facts card uses its own to avoid clashing
  /// with the header thumb in the same tree).
  final Key thumbKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final serverBytes = ref
        .watch(vehiclePhotoContentProvider(jobId))
        .asData
        ?.value;
    final local = ref.watch(vehicleCoverLocalProvider(jobId)).asData?.value;
    final hasServer = serverBytes != null && serverBytes.isNotEmpty;
    // TCH-03/REC-11: a cover kept locally (queued or refused) still renders,
    // with the shared state badge instead of looking like no photo at all.
    final showLocal = !hasServer && local != null;
    final bytes = showLocal ? local.bytes : serverBytes;
    final localState = local == null
        ? null
        : (local.isRejected ? EvidenceState.rejected : EvidenceState.captured);
    final state = (bytes == null || bytes.isEmpty)
        ? EvidenceState.required
        : EvidenceState.uploaded;
    final thumb = SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(TorqueTokens.radiusField),
                border: Border.all(
                  color: state == EvidenceState.required || showLocal
                      ? TorquePalette.warning
                      : TorquePalette.border,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(TorqueTokens.radiusField),
                child: (bytes == null || bytes.isEmpty)
                    ? ColoredBox(
                        color: TorquePalette.sunken,
                        child: Icon(
                          EvidenceTypeVisual.photo.icon,
                          size: 22,
                          color: TorquePalette.muted,
                        ),
                      )
                    : Image.memory(
                        Uint8List.fromList(bytes),
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      ),
              ),
            ),
          ),
          if (showLocal)
            PositionedDirectional(
              start: 2,
              bottom: 2,
              child: EvidenceStateBadge(
                key: const Key('vehicle-photo-thumb-queued'),
                state: localState!,
              ),
            )
          else
            PositionedDirectional(
              end: 0,
              bottom: 0,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: TorquePalette.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: TorquePalette.border),
                ),
                child: const Icon(
                  Icons.refresh,
                  size: 12,
                  color: TorquePalette.muted,
                ),
              ),
            ),
        ],
      ),
    );
    if (onRetake == null) return thumb;
    return Semantics(
      button: true,
      label: showLocal
          ? '${t(TechnicianKeys.vehiclePhotoRetake)}, '
                '${t(localState == EvidenceState.rejected ? TechnicianKeys.rejected : TechnicianKeys.technicianEvidenceStateQueued)}'
          : t(TechnicianKeys.vehiclePhotoRetake),
      child: Tooltip(
        message: t(TechnicianKeys.vehiclePhotoRetake),
        child: InkWell(
          key: thumbKey,
          onTap: onRetake,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusField),
          child: thumb,
        ),
      ),
    );
  }
}
