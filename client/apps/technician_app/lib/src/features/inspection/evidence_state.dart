/// T-09: one evidence vocabulary shared by every technician surface.
///
/// Evidence appears on several surfaces (item capture strip, upload queue,
/// vehicle cover photo, summary list, viewer) and each used to spell its own
/// states and type icons. This library is the single source for the lifecycle
/// states, the type visuals, the state badge and the requirement count chips;
/// the surfaces keep their own layout and read from here.
library;

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_requirement.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/features/inspection/evidence_validation.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_validation.dart';

/// Where one evidence artifact or requirement slot is in its lifecycle.
enum EvidenceState {
  /// A configured requirement with nothing captured yet.
  required,

  /// Kept on this device and waiting to be sent (offline queue included).
  captured,

  /// Content is being sent right now.
  uploading,

  /// Accepted by the server.
  uploaded,

  /// Retryable failure (network, timeout, throttling, 5xx, auth).
  failed,

  /// Permanent refusal: retrying the same bytes cannot succeed, the reason
  /// says what to change. The technician replaces or deletes it.
  rejected;

  bool get isProblem => this == failed || this == rejected;

  /// Only a retryable failure earns the retry affordance; retrying a
  /// rejection would loop on the same bytes.
  bool get canRetry => this == failed;
}

/// Served label, icon and tone per state. Labels come from the existing
/// technician key universe (no ARB edit in T-09).
extension EvidenceStateVisuals on EvidenceState {
  UiMessageKey? get labelKey => switch (this) {
    EvidenceState.required => TechnicianKeys.technicianEvidenceStateRequired,
    EvidenceState.captured => TechnicianKeys.technicianEvidenceStateQueued,
    EvidenceState.uploading => TechnicianKeys.technicianEvidenceStateUploading,
    EvidenceState.uploaded => TechnicianKeys.technicianEvidenceStateComplete,
    EvidenceState.failed => TechnicianKeys.technicianEvidenceStateFailed,
    EvidenceState.rejected => TechnicianKeys.rejected,
  };

  /// The chip text; an uploaded artifact needs none - its presence is the
  /// proof. The full [labelKey] stays for semantics.
  UiMessageKey? get badgeLabelKey =>
      this == EvidenceState.uploaded ? null : labelKey;

  IconData get icon => switch (this) {
    EvidenceState.required => Icons.add_circle_outline,
    EvidenceState.captured => Icons.cloud_queue_outlined,
    EvidenceState.uploading => Icons.cloud_upload_outlined,
    EvidenceState.uploaded => Icons.check_circle_outline,
    EvidenceState.failed => Icons.error_outline,
    EvidenceState.rejected => Icons.block,
  };

  ({Color background, Color foreground}) get colors => switch (this) {
    EvidenceState.required => (
      background: TorquePalette.warningSoft,
      foreground: TorquePalette.warning,
    ),
    EvidenceState.captured => (
      background: TorquePalette.warningSoft,
      foreground: TorquePalette.ink,
    ),
    EvidenceState.uploading => (
      background: TorquePalette.ink.withValues(alpha: 0.84),
      foreground: TorquePalette.surface,
    ),
    EvidenceState.uploaded => (
      background: TorquePalette.doneSoft,
      foreground: TorquePalette.done,
    ),
    EvidenceState.failed => (
      background: TorquePalette.warningSoft,
      foreground: TorquePalette.warning,
    ),
    EvidenceState.rejected => (
      background: TorquePalette.dangerSoft,
      foreground: TorquePalette.danger,
    ),
  };
}

/// Icon + served label for one evidence type (PHOTO/VIDEO/DOCUMENT).
class EvidenceTypeVisual {
  const EvidenceTypeVisual({required this.icon, required this.labelKey});

  final IconData icon;
  final UiMessageKey labelKey;

  static const photo = EvidenceTypeVisual(
    icon: Icons.photo_outlined,
    labelKey: TechnicianKeys.technicianPhoto,
  );
  static const video = EvidenceTypeVisual(
    icon: Icons.videocam_outlined,
    labelKey: TechnicianKeys.technicianVideo,
  );
  static const document = EvidenceTypeVisual(
    icon: Icons.description_outlined,
    labelKey: TechnicianKeys.technicianDocument,
  );

  /// Unknown types fall back to the photo visual (the capture default).
  static EvidenceTypeVisual of(String type) {
    if (type == 'VIDEO') return video;
    if (type == 'DOCUMENT') return document;
    return photo;
  }
}

/// Short file name for a document tile: the mime subtype in caps.
String evidenceFileShortName(String? mime) {
  final trimmed = (mime ?? '').trim();
  final parts = trimmed.split('/');
  final subtype = parts.length > 1 ? parts.last.trim() : trimmed;
  return subtype.isEmpty ? 'FILE' : subtype.toUpperCase();
}

/// Derives the shared state from one served/local row plus the live queue.
EvidenceState evidenceStateFor({
  required Evidence item,
  required EvidenceUploadState upload,
  required String? uploadingSha,
  required String? failedSha,
}) {
  final sha = item.sha256;
  if (uploadingSha != null &&
      sha != null &&
      uploadingSha == sha &&
      (upload.stage == EvidenceUploadStage.capturing ||
          upload.stage == EvidenceUploadStage.uploading)) {
    return EvidenceState.uploading;
  }
  if (failedSha != null && sha != null && failedSha == sha) {
    return isPermanentEvidenceFailure(upload)
        ? EvidenceState.rejected
        : EvidenceState.failed;
  }
  // TCH-03/REC-11: a refusal persisted with the local row still reads as
  // rejected after a restart, when the live queue state is gone.
  if (item.rejection != null) {
    return EvidenceState.rejected;
  }
  if (item.id.startsWith('local-')) {
    return EvidenceState.captured;
  }
  return EvidenceState.uploaded;
}

/// A failure the same bytes cannot get past: client validation, or a 4xx
/// the server will repeat. Auth (401), timeout (408) and throttling (429)
/// stay retryable.
bool isPermanentEvidenceFailure(EvidenceUploadState upload) {
  if (upload.failure != null) {
    return true;
  }
  final error = upload.error;
  if (error is! AppFailure) {
    return false;
  }
  return isPermanentEvidenceStatus(error.statusCode);
}

/// The reason shown for a failed/rejected upload, in the technician's
/// language; null when neither the live queue nor the persisted
/// [Evidence.rejection] carries one.
String? evidenceProblemReason(
  UiStrings t,
  EvidenceUploadState upload,
  String language, {
  Evidence? item,
}) {
  final failure = upload.failure;
  if (failure != null) {
    return evidenceFailureCopy(t, failure);
  }
  final error = upload.error;
  if (error != null) {
    return serverEvidenceErrorCopy(t, error, language);
  }
  final persisted = item?.rejection;
  return persisted == null
      ? null
      : serverEvidenceErrorCopy(t, persisted.toFailure(), language);
}

/// One requirement line of an item's evidence rules: a type, how many are
/// captured and how many the config demands.
class EvidenceRequirementSlot {
  const EvidenceRequirementSlot({
    required this.type,
    required this.captured,
    required this.required,
  });

  final String type;
  final int captured;
  final int required;

  bool get met => captured >= required;

  /// Chips read as "n / m required"; extras beyond the minimum are the
  /// strip's job, so the count is clamped for display.
  int get shownCaptured => captured > required ? required : captured;
}

/// Slots in capture order, driven purely by the item's evidence rules
/// (never a hardcoded type list).
List<EvidenceRequirementSlot> evidenceSlotsFor({
  required EvidenceRequirement requirement,
  required int photos,
  required int videos,
  required int documents,
}) {
  final slots = <EvidenceRequirementSlot>[];
  if (requirement.minPhotos > 0) {
    slots.add(
      EvidenceRequirementSlot(
        type: 'PHOTO',
        captured: photos,
        required: requirement.minPhotos,
      ),
    );
  }
  if (requirement.minVideos > 0) {
    slots.add(
      EvidenceRequirementSlot(
        type: 'VIDEO',
        captured: videos,
        required: requirement.minVideos,
      ),
    );
  }
  if (requirement.requiresDocument) {
    slots.add(
      EvidenceRequirementSlot(
        type: 'DOCUMENT',
        captured: documents,
        required: 1,
      ),
    );
  }
  return slots;
}
