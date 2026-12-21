import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_sheet.dart';
import 'package:technician_app/src/features/inspection/evidence_state.dart';
import 'package:technician_app/src/features/inspection/evidence_state_widgets.dart';
import 'package:technician_app/src/features/inspection/evidence_validation.dart';
import 'package:technician_app/src/features/inspection/item_validation.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

part 'vehicle_photo_gate_offline.dart';

/// Full-surface cover-photo prompt, and the small affordances used once a
/// photo already exists. (Torque rebuild, T8 — behaviour and keys
/// preserved from the Pit version.)
class VehiclePhotoGate extends ConsumerStatefulWidget {
  const VehiclePhotoGate({
    required this.jobId,
    required this.onDone,
    this.onContinueWithoutPhoto,
    this.evidenceTypes = const <ReferenceRecord>[],
    super.key,
  });

  final String jobId;
  final VoidCallback onDone;

  /// Escape hatch shown whenever the caller provides it (the job
  /// board always offers it); null hides it.
  final VoidCallback? onContinueWithoutPhoto;

  /// Served `evidence-type` reference records used by the capture sheet.
  final List<ReferenceRecord> evidenceTypes;

  @override
  ConsumerState<VehiclePhotoGate> createState() => _VehiclePhotoGateState();
}

class _VehiclePhotoGateState extends ConsumerState<VehiclePhotoGate> {
  bool _busy = false;
  double? _progress;
  String? _error;
  bool _rejected = false;

  /// TCH-03/REC-11: the capture was kept on this device and queued because
  /// the network was unavailable (never shown as a failure).
  bool _queued = false;
  CapturedEvidence? _pending;

  EvidenceState get _state {
    if (_busy) {
      return EvidenceState.uploading;
    }
    if (_queued) {
      return EvidenceState.captured;
    }
    if (_error == null) {
      return EvidenceState.required;
    }
    return _rejected ? EvidenceState.rejected : EvidenceState.failed;
  }

  Future<void> _openCaptureSheet() async {
    if (_busy) return;
    // Vehicle cover is photo-only: offer just the PHOTO type so the
    // picker (shown only for >1 types) stays hidden here.
    final request = await showEvidenceCaptureSheet(
      context,
      evidenceTypes: widget.evidenceTypes
          .where((r) => r.code == 'PHOTO')
          .toList(growable: false),
      evidenceType: 'PHOTO',
    );
    if (!mounted || request == null) return;
    await _pick(request.source);
  }

  Future<void> _pick(EvidenceSource source) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _rejected = false;
      _queued = false;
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
          _rejected = true;
          _error = _captureError(UiStrings.of(context), error.failure);
        });
      }
    } on Object catch (error) {
      if (mounted) {
        final t = UiStrings.of(context);
        setState(() {
          _busy = false;
          _rejected = _isPermanent(error);
          _error = _rejected
              ? serverEvidenceErrorCopy(
                  t,
                  error,
                  Localizations.localeOf(context).languageCode,
                )
              : t(TechnicianKeys.vehiclePhotoFailed);
        });
      }
    }
  }

  bool _isPermanent(Object error) =>
      error is AppFailure && isPermanentEvidenceStatus(error.statusCode);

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
    final sha = sha256Hex(captured.bytes);
    final request = VehiclePhotoInitRequest(
      mime: captured.mime,
      bytes: captured.bytes.length,
      sha256: sha,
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
      await _discardQueuedCover();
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
        _rejected = false;
        _queued = false;
        _pending = null;
      });
      widget.onDone();
    } on Object catch (error) {
      if (mounted && isNetworkFailure(error)) {
        // Offline is not a failure: the cover is kept locally and queued.
        final queued = await _queueOffline(captured, sha);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _progress = null;
          _queued = queued;
          _error = queued
              ? null
              : UiStrings.of(context)(TechnicianKeys.vehiclePhotoFailed);
          _pending = null;
        });
        if (queued) widget.onDone();
        return;
      }
      if (mounted) {
        final t = UiStrings.of(context);
        final rejected = _isPermanent(error);
        setState(() {
          _busy = false;
          _progress = null;
          _rejected = rejected;
          _error = rejected
              ? serverEvidenceErrorCopy(
                  t,
                  error,
                  Localizations.localeOf(context).languageCode,
                )
              : t(TechnicianKeys.vehiclePhotoFailed);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    return Column(
      key: const Key('vehicle-photo-gate'),
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.all(TorqueTokens.s16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: TorqueSurface(
                  padding: const EdgeInsets.all(TorqueTokens.s20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          padding: const EdgeInsetsDirectional.all(
                            TorqueTokens.s4,
                          ),
                          decoration: BoxDecoration(
                            color: TorquePalette.sunken,
                            borderRadius: BorderRadius.circular(
                              TorqueTokens.radiusCard,
                            ),
                            border: Border.all(
                              color: _state == EvidenceState.required
                                  ? TorquePalette.border
                                  : _state.colors.foreground,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                EvidenceTypeVisual.photo.icon,
                                size: 24,
                                color: TorquePalette.muted,
                              ),
                              const SizedBox(height: 2),
                              EvidenceStateBadge(state: _state),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: TorqueTokens.s16),
                      Text(
                        t(TechnicianKeys.vehiclePhotoTitle),
                        textAlign: TextAlign.center,
                        style: type.page,
                      ),
                      const SizedBox(height: TorqueTokens.s8),
                      Text(
                        t(TechnicianKeys.vehiclePhotoBody),
                        textAlign: TextAlign.center,
                        style: type.body.copyWith(color: TorquePalette.muted),
                      ),
                      if (_busy) ...[
                        const SizedBox(height: TorqueTokens.s20),
                        Text(
                          t(TechnicianKeys.vehiclePhotoUploading),
                          style: type.meta.copyWith(color: TorquePalette.muted),
                        ),
                        const SizedBox(height: TorqueTokens.s8),
                        TorqueProgress(value: _progress ?? 0),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: TorqueTokens.s16),
                        TorqueBanner(
                          tone: TorqueBannerTone.danger,
                          icon: Icons.error_outline,
                          message: _error!,
                        ),
                        const SizedBox(height: TorqueTokens.s12),
                        if (_pending != null)
                          Align(
                            alignment: Alignment.center,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 360),
                              child: TorqueButton(
                                key: const Key('vehicle-photo-retry'),
                                label: t(TechnicianKeys.technicianRetryUpload),
                                icon: Icons.refresh,
                                variant: TorqueButtonVariant.tonal,
                                expand: true,
                                onPressed: _busy
                                    ? null
                                    : () => _upload(_pending!),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Pinned thumb-zone actions (capped at 360, DESIGN QA11).
        Container(
          decoration: const BoxDecoration(
            color: TorquePalette.surface,
            border: Border(top: BorderSide(color: TorquePalette.border)),
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(
            TorqueTokens.s16,
            TorqueTokens.s8,
            TorqueTokens.s16,
            TorqueTokens.s8,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.center,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: TorqueButton(
                      key: const Key('vehicle-photo-add'),
                      label: t(TechnicianKeys.technicianJobAddPhoto),
                      icon: Icons.add_a_photo_outlined,
                      expand: true,
                      onPressed: _busy ? null : _openCaptureSheet,
                    ),
                  ),
                ),
                if (widget.onContinueWithoutPhoto != null) ...[
                  const SizedBox(height: TorqueTokens.s8),
                  Align(
                    alignment: Alignment.center,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TorqueButton(
                        key: const Key('vehicle-photo-continue'),
                        label: t(
                          TechnicianKeys.technicianJobContinueWithoutPhoto,
                        ),
                        variant: TorqueButtonVariant.text,
                        expand: true,
                        onPressed: _busy ? null : widget.onContinueWithoutPhoto,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
