import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_state.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Non-blocking photo-missing banner for the job board (T3): one warning
/// row with the capture action. Tapping Add opens the full capture gate
/// (VehiclePhotoGate, unchanged); the list stays usable underneath.
class TorqueVehiclePhotoBanner extends StatelessWidget {
  const TorqueVehiclePhotoBanner({required this.onAdd, super.key});

  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    return Container(
      key: const Key('vehicle-photo-banner'),
      padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
      decoration: BoxDecoration(
        color: TorquePalette.warningSoft,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.photo_outlined,
            size: 20,
            color: TorquePalette.warning,
          ),
          const SizedBox(width: TorqueTokens.s8),
          Expanded(
            child: Text(
              t(TechnicianKeys.technicianJobPhotoMissing),
              style: type.bodySm.copyWith(
                color: TorquePalette.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (onAdd != null) ...[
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
    final bytes = ref.watch(vehiclePhotoContentProvider(jobId)).asData?.value;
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
                  color: state == EvidenceState.required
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
      label: t(TechnicianKeys.vehiclePhotoRetake),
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
