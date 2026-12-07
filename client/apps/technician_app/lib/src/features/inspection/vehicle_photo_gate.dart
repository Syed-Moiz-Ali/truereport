import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/evidence_validation.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Full-surface cover-photo prompt, and the small affordances used once a
/// photo already exists.
class VehiclePhotoGate extends ConsumerStatefulWidget {
  const VehiclePhotoGate({
    required this.jobId,
    required this.onDone,
    this.onContinueWithoutPhoto,
    super.key,
  });

  final String jobId;
  final VoidCallback onDone;

  /// Shown only after an upload failure; null hides the escape hatch.
  final VoidCallback? onContinueWithoutPhoto;

  @override
  ConsumerState<VehiclePhotoGate> createState() => _VehiclePhotoGateState();
}

class _VehiclePhotoGateState extends ConsumerState<VehiclePhotoGate> {
  bool _busy = false;
  double? _progress;
  String? _error;
  CapturedEvidence? _pending;

  Future<void> _pick(EvidenceSource source) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _progress = null;
    });
    try {
      final captured = await ref
          .read(evidenceCaptureServiceProvider)
          .captureVehiclePhoto(source: source);
      if (!mounted) return;
      if (captured == null) {
        setState(() => _busy = false);
        return;
      }
      _pending = captured;
      await _upload(captured);
    } on EvidenceCaptureException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _captureError(UiStrings.of(context), error.failure);
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = UiStrings.of(context)(TechnicianKeys.vehiclePhotoFailed);
        });
      }
    }
  }

  String _captureError(UiStrings t, EvidenceValidationFailure failure) {
    return switch (failure) {
      EvidenceValidationFailure.unsupportedPhotoType => t(
        TechnicianKeys.vehiclePhotoUnsupportedType,
      ),
      EvidenceValidationFailure.resolutionTooLow => t(
        TechnicianKeys.vehiclePhotoTooSmall,
      ),
      EvidenceValidationFailure.tooLarge => t(
        TechnicianKeys.vehiclePhotoTooLarge,
      ),
      _ => t(TechnicianKeys.vehiclePhotoFailed),
    };
  }

  Future<void> _upload(CapturedEvidence captured) async {
    if (!mounted) return;
    final api = ref.read(technicianApiProvider);
    final request = VehiclePhotoInitRequest(
      mime: captured.mime,
      bytes: captured.bytes.length,
      sha256: sha256Hex(captured.bytes),
      capturedAt: captured.capturedAt,
      captureSource: captured.captureSource,
    );
    try {
      final photo = await api.initVehiclePhoto(widget.jobId, request);
      await api.uploadVehiclePhotoContent(
        widget.jobId,
        photo.id,
        captured.bytes,
        contentType: captured.mime,
        onSendProgress: (sent, total) {
          if (!mounted) return;
          setState(() {
            _progress = total > 0 ? sent / total : null;
          });
        },
      );
      await api.completeVehiclePhoto(widget.jobId, photo.id);
      if (!mounted) return;
      // The photo provider short-circuits on the cached summary
      // (hasVehiclePhoto). Without refreshing it, the provider keeps
      // returning null and the gate reopens in a loop after a successful
      // upload — the technician never reaches the next screen.
      ref.invalidate(technicianSummaryProvider(widget.jobId));
      ref.invalidate(vehiclePhotoProvider(widget.jobId));
      ref.invalidate(vehiclePhotoContentProvider(widget.jobId));
      setState(() {
        _busy = false;
        _progress = null;
        _error = null;
        _pending = null;
      });
      widget.onDone();
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
          _error = UiStrings.of(context)(TechnicianKeys.vehiclePhotoFailed);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    return SingleChildScrollView(
      key: const Key('vehicle-photo-gate'),
      padding: EdgeInsetsDirectional.all(pit.space.s16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: PitTokens.widthForm),
          child: PitCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: pit.colors.surfaceMuted,
                      borderRadius: BorderRadius.circular(pit.radius.card),
                      border: Border.all(color: pit.colors.border),
                    ),
                    child: Icon(
                      Icons.photo_camera_front_outlined,
                      size: 32,
                      color: pit.colors.ink2,
                    ),
                  ),
                ),
                SizedBox(height: pit.space.s16),
                Text(
                  t(TechnicianKeys.vehiclePhotoTitle),
                  textAlign: TextAlign.center,
                  style: pit.type.page,
                ),
                SizedBox(height: pit.space.s8),
                Text(
                  t(TechnicianKeys.vehiclePhotoBody),
                  textAlign: TextAlign.center,
                  style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
                ),
                SizedBox(height: pit.space.s20),
                PitButton(
                  key: const Key('vehicle-photo-camera'),
                  label: t(TechnicianKeys.technicianCapturePhoto),
                  icon: Icons.photo_camera_outlined,
                  expand: true,
                  onPressed: _busy ? null : () => _pick(EvidenceSource.camera),
                ),
                SizedBox(height: pit.space.s12),
                PitButton(
                  key: const Key('vehicle-photo-gallery'),
                  label: t(TechnicianKeys.photoSourceGallery),
                  icon: Icons.photo_library_outlined,
                  variant: PitButtonVariant.tonal,
                  expand: true,
                  onPressed: _busy ? null : () => _pick(EvidenceSource.file),
                ),
                if (widget.onContinueWithoutPhoto != null) ...[
                  SizedBox(height: pit.space.s12),
                  PitButton(
                    key: const Key('vehicle-photo-continue'),
                    label: t(TechnicianKeys.technicianJobContinueWithoutPhoto),
                    variant: PitButtonVariant.text,
                    expand: true,
                    onPressed: _busy ? null : widget.onContinueWithoutPhoto,
                  ),
                ],
                if (_busy) ...[
                  SizedBox(height: pit.space.s16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(pit.radius.pill),
                    child: LinearProgressIndicator(
                      value: _progress,
                      minHeight: 6,
                      backgroundColor: pit.colors.surfaceSunken,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        pit.colors.accent,
                      ),
                    ),
                  ),
                  SizedBox(height: pit.space.s8),
                  Text(
                    t(TechnicianKeys.vehiclePhotoUploading),
                    textAlign: TextAlign.center,
                    style: pit.type.meta,
                  ),
                ],
                if (_error != null) ...[
                  SizedBox(height: pit.space.s16),
                  PitNote(
                    tone: PitTone.danger,
                    icon: Icons.error_outline,
                    message: _error!,
                  ),
                  SizedBox(height: pit.space.s12),
                  if (_pending != null)
                    PitButton(
                      key: const Key('vehicle-photo-retry'),
                      label: t(TechnicianKeys.technicianRetryUpload),
                      icon: Icons.refresh,
                      variant: PitButtonVariant.tonal,
                      expand: true,
                      onPressed: _busy ? null : () => _upload(_pending!),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class VehiclePhotoBanner extends StatelessWidget {
  const VehiclePhotoBanner({required this.onAdd, super.key});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    return Container(
      key: const Key('vehicle-photo-banner'),
      padding: EdgeInsetsDirectional.all(pit.space.s12),
      decoration: BoxDecoration(
        color: pit.colors.surfaceMuted,
        borderRadius: BorderRadius.circular(pit.radius.card),
        border: Border.all(color: pit.colors.border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.add_a_photo_outlined,
            size: pit.space.s20,
            color: pit.colors.ink2,
          ),
          SizedBox(width: pit.space.s12),
          Expanded(
            child: Text(
              t(TechnicianKeys.technicianJobPhotoMissing),
              style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
            ),
          ),
          SizedBox(width: pit.space.s8),
          PitButton(
            key: const Key('vehicle-photo-banner-add'),
            label: t(TechnicianKeys.technicianJobAddPhoto),
            variant: PitButtonVariant.tonal,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

/// Small header thumbnail with a Retake tap target (44 px).
class VehiclePhotoThumb extends ConsumerWidget {
  const VehiclePhotoThumb({
    required this.jobId,
    required this.onRetake,
    super.key,
  });

  final String jobId;
  final VoidCallback onRetake;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final bytes = ref.watch(vehiclePhotoContentProvider(jobId)).asData?.value;
    return Semantics(
      button: true,
      label: t(TechnicianKeys.vehiclePhotoRetake),
      child: Tooltip(
        message: t(TechnicianKeys.vehiclePhotoRetake),
        child: InkWell(
          key: const Key('vehicle-photo-retake'),
          onTap: onRetake,
          borderRadius: BorderRadius.circular(pit.radius.control),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(pit.radius.control),
                    child: (bytes == null || bytes.isEmpty)
                        ? ColoredBox(
                            color: pit.colors.surfaceMuted,
                            child: Icon(
                              Icons.photo_camera_front_outlined,
                              size: 20,
                              color: pit.colors.ink2,
                            ),
                          )
                        : Image.memory(
                            Uint8List.fromList(bytes),
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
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
                      color: pit.colors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: pit.colors.border),
                    ),
                    child: Icon(
                      Icons.refresh,
                      size: 12,
                      color: pit.colors.ink2,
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
