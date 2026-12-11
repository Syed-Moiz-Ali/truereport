import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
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
            Icons.add_a_photo_outlined,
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
    super.key,
  });

  final String jobId;
  final VoidCallback onRetake;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final bytes = ref.watch(vehiclePhotoContentProvider(jobId)).asData?.value;
    return Semantics(
      button: true,
      label: t(TechnicianKeys.vehiclePhotoRetake),
      child: Tooltip(
        message: t(TechnicianKeys.vehiclePhotoRetake),
        child: InkWell(
          key: const Key('vehicle-photo-retake'),
          onTap: onRetake,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusField),
          child: SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        TorqueTokens.radiusField,
                      ),
                      border: Border.all(color: TorquePalette.border),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        TorqueTokens.radiusField,
                      ),
                      child: (bytes == null || bytes.isEmpty)
                          ? const ColoredBox(
                              color: TorquePalette.sunken,
                              child: Icon(
                                Icons.photo_camera_front_outlined,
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
          ),
        ),
      ),
    );
  }
}
