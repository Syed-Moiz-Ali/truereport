import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_state.dart';
import 'package:technician_app/src/features/inspection/evidence_state_widgets.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';
import 'item_evidence_strip.dart';
import 'item_queue_panel.dart';
import 'item_validation.dart';

/// Evidence section (T4): required-count header (amber unmet /
/// emerald met), 80px thumbnail strip (local pending = amber ring,
/// synced = plain), capture tiles into the existing capture path,
/// upload progress/retry/cancel, and the required-missing hint.
/// Ported 1:1 from the legacy section; capture sheet wiring is
/// unchanged (T4b rebuilds the sheet itself).
class ItemEvidenceSection extends StatelessWidget {
  const ItemEvidenceSection({
    required this.controller,
    required this.upload,
    required this.uploadingSha,
    required this.failedSha,
    required this.interactive,
    required this.onOpen,
    required this.onDelete,
    required this.loadBytes,
    required this.onCapturePhoto,
    required this.onCaptureVideo,
    this.onCaptureDocument,
    this.onAnnotate,
    this.busy = false,
    this.progressLabel,
    this.onCancel,
    this.failed = false,
    this.onRetry,
    this.error,
    this.queued = false,
    super.key,
  });

  final ItemAssessmentController controller;
  final EvidenceUploadState upload;
  final String? uploadingSha;
  final String? failedSha;
  final bool interactive;
  final ValueChanged<Evidence> onOpen;
  final ValueChanged<Evidence> onDelete;
  final Future<Uint8List?> Function(Evidence item) loadBytes;
  final VoidCallback onCapturePhoto;
  final VoidCallback onCaptureVideo;
  final VoidCallback? onCaptureDocument;

  /// Annotate (markup) for a photo tile; null hides the menu entry.
  /// The host gates this to editable items.
  final ValueChanged<Evidence>? onAnnotate;
  final bool busy;
  final String? progressLabel;
  final VoidCallback? onCancel;
  final bool failed;
  final VoidCallback? onRetry;
  final String? error;
  final bool queued;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final c = controller;
    final requirement = c.evidenceRequirement;
    final satisfied = c.evidenceSatisfied;
    final slots = evidenceSlotsFor(
      requirement: requirement,
      photos: c.photoCount,
      videos: c.videoCount,
      documents: c.documentCount,
    );

    final tiles = <Widget>[
      if (c.evidence.isNotEmpty)
        ItemEvidenceStrip(
          items: c.evidence,
          upload: upload,
          uploadingSha: uploadingSha,
          failedSha: failedSha,
          interactive: interactive,
          onOpen: onOpen,
          onDelete: onDelete,
          loadBytes: loadBytes,
          onRetryFailed: onRetry == null || !interactive
              ? null
              : (_) => onRetry!(),
          onRetake: !interactive
              ? null
              : (e) =>
                    (e.isPhoto
                            ? onCapturePhoto
                            : e.isVideo
                            ? onCaptureVideo
                            : onCaptureDocument)
                        ?.call(),
          onAnnotate: interactive ? onAnnotate : null,
        ),
      // Read-only keeps the requirement visible: a missing capture has no
      // add tile there, so it renders as the shared required placeholder.
      if (!interactive)
        for (final slot in slots.where((slot) => !slot.met))
          EvidenceRequiredTile(
            key: ValueKey<String>('evidence-required-${slot.type}'),
            type: slot.type,
          ),
      if (interactive && !busy) ...[
        _CaptureTile(
          key: const Key('item-evidence-add-photo'),
          icon: Icons.photo_camera_outlined,
          label: t(TechnicianKeys.technicianItemAddPhoto),
          onTap: onCapturePhoto,
        ),
        _CaptureTile(
          key: const Key('item-evidence-add-video'),
          icon: Icons.videocam_outlined,
          label: t(TechnicianKeys.technicianItemAddVideo),
          onTap: onCaptureVideo,
        ),
        if (requirement.requiresDocument && onCaptureDocument != null)
          _CaptureTile(
            key: const Key('item-evidence-add-document'),
            icon: Icons.description_outlined,
            label: t(TechnicianKeys.technicianItemAddDocument),
            onTap: onCaptureDocument!,
          ),
      ],
    ];

    final missingParts = <String>[
      if (c.photoCount < requirement.minPhotos)
        t(TechnicianKeys.technicianItemMorePhotosRequired, {
          'count': requirement.minPhotos - c.photoCount,
        }),
      if (c.videoCount < requirement.minVideos)
        t(TechnicianKeys.technicianItemMoreVideosRequired, {
          'count': requirement.minVideos - c.videoCount,
        }),
      if (requirement.requiresDocument && c.documentCount < 1)
        t(TechnicianKeys.technicianItemMoreDocsRequired, {'count': 1}),
    ];

    // The queue panel owns retry when it shows the failed row;
    // otherwise the banner carries it (never both).
    final panelShowsFailed =
        failedSha != null &&
        (c.evidence.any((e) => e.sha256 == failedSha) ||
            upload.stage == EvidenceUploadStage.failed);
    final retryAction =
        !panelShowsFailed &&
            ((error != null && failed && onRetry != null) ||
                (failed && onRetry != null))
        ? TorqueButton(
            key: const Key('item-evidence-retry'),
            label: t(TechnicianKeys.technicianRetryUpload),
            variant: TorqueButtonVariant.text,
            onPressed: onRetry,
          )
        : null;

    // TCH-03/REC-11: a refusal persisted with the local row is shown after a
    // restart too, when the live upload state no longer exists.
    final persistedRejection = _firstRejection(c.evidence);
    final shownError =
        error ??
        (persistedRejection == null
            ? null
            : serverEvidenceErrorCopy(
                t,
                persistedRejection.toFailure(),
                Localizations.localeOf(context).languageCode,
              ));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(
          title: t(TechnicianKeys.technicianItemEvidenceTitle),
        ),
        if (slots.isNotEmpty) ...[
          const SizedBox(height: TorqueTokens.s8),
          EvidenceRequirementChips(slots: slots),
        ],
        const SizedBox(height: TorqueTokens.s12),
        if (tiles.isNotEmpty)
          Wrap(
            spacing: TorqueTokens.s8,
            runSpacing: TorqueTokens.s8,
            children: tiles,
          ),
        ItemUploadQueuePanel(
          controller: c,
          upload: upload,
          uploadingSha: uploadingSha,
          failedSha: failedSha,
          interactive: interactive,
          progressLabel: progressLabel,
          onRetry: onRetry,
          onCancel: onCancel,
          onDelete: onDelete,
        ),
        if (busy) ...[
          const SizedBox(height: TorqueTokens.s12),
          // Determinate only: no invented progress while capturing.
          if (upload.progress != null) TorqueProgress(value: upload.progress!),
          if (progressLabel != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: TorqueTokens.s4),
              child: Text(progressLabel!, style: context.torque.type.meta),
            ),
          if (onCancel != null) ...[
            const SizedBox(height: TorqueTokens.s8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TorqueButton(
                key: const Key('item-evidence-cancel'),
                label: t(TechnicianKeys.cancel),
                variant: TorqueButtonVariant.text,
                onPressed: onCancel,
              ),
            ),
          ],
        ],
        if (shownError != null && shownError.isNotEmpty) ...[
          const SizedBox(height: TorqueTokens.s12),
          TorqueBanner(
            tone: TorqueBannerTone.danger,
            icon: Icons.error_outline,
            message: shownError,
            action: retryAction,
          ),
        ] else if (failed && onRetry != null) ...[
          const SizedBox(height: TorqueTokens.s12),
          TorqueBanner(
            tone: TorqueBannerTone.danger,
            icon: Icons.error_outline,
            message: t(TechnicianKeys.technicianEvidenceFailed),
            action: retryAction,
          ),
        ],
        if (queued) ...[
          const SizedBox(height: TorqueTokens.s12),
          TorqueBanner(
            tone: TorqueBannerTone.info,
            icon: Icons.cloud_queue_outlined,
            message: t(TechnicianKeys.technicianEvidenceQueued),
          ),
        ],
        if (interactive && !satisfied && missingParts.isNotEmpty) ...[
          const SizedBox(height: TorqueTokens.s12),
          TorqueBanner(
            tone: TorqueBannerTone.signal,
            icon: Icons.warning_amber_rounded,
            message: missingParts.join('\n'),
          ),
        ],
      ],
    );
  }
}

EvidenceRejection? _firstRejection(List<Evidence> evidence) {
  for (final item in evidence) {
    if (item.rejection != null) {
      return item.rejection;
    }
  }
  return null;
}

class _CaptureTile extends StatelessWidget {
  const _CaptureTile({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: TorquePalette.surfaceMuted,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
          child: Container(
            constraints: const BoxConstraints(minWidth: 80, minHeight: 80),
            padding: const EdgeInsetsDirectional.all(TorqueTokens.s8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
              border: Border.all(color: TorquePalette.borderStrong),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: TorquePalette.ink),
                const SizedBox(height: TorqueTokens.s4),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: type.micro.copyWith(
                    color: TorquePalette.ink,
                    fontWeight: FontWeight.w600,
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
