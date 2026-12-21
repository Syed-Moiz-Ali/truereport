import 'package:core/core.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_validation.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';

/// Maps a typed [ItemValidationIssue] to localized copy for the muted
/// validation line above the save bar (T4). Evidence copy names the
/// exact missing counts ("2 photos required") from the live
/// requirement, matching the evidence section hints.
String validationIssueCopy(
  UiStrings t,
  ItemValidationIssue issue,
  ItemAssessmentController controller,
) {
  return switch (issue.kind) {
    // Ordering copy (T4b A3): with bands, the next step may be either
    // choosing a result or entering the reading.
    ItemValidationKind.resultRequired =>
      controller.measurementRequired
          ? t(TechnicianKeys.technicianChooseResultOrReading)
          : t(TechnicianKeys.assessmentRequired),
    ItemValidationKind.measurementRequired => t(
      TechnicianKeys.technicianMeasurementRequired,
    ),
    ItemValidationKind.scoreRequired => t(TechnicianKeys.requiredField),
    ItemValidationKind.scoreOutOfRange => t(
      TechnicianKeys.technicianScoreOutOfRange,
      {
        'min': controller.selectedScoreBand?.minScore ?? '',
        'max': controller.selectedScoreBand?.maxScore ?? '',
      },
    ),
    ItemValidationKind.scoreOverrideReasonRequired => t(
      TechnicianKeys.commonReasonRequired,
    ),
    ItemValidationKind.evidenceRequired => _evidenceCopy(t, controller),
    ItemValidationKind.issueFieldRequired => t(
      TechnicianKeys.technicianIssueFieldRequired,
    ),
    ItemValidationKind.noteRequired => t(TechnicianKeys.requiredField),
    ItemValidationKind.noteTooShort => t(TechnicianKeys.technicianNotesHint, {
      'count': controller.minNotesChars,
    }),
    ItemValidationKind.reasonRequired => t(TechnicianKeys.commonReasonRequired),
    ItemValidationKind.stageBlocked =>
      controller.prerequisiteStageName == null
          ? t(TechnicianKeys.blocked)
          : '${t(TechnicianKeys.blocked)}: ${controller.prerequisiteStageName}',
    ItemValidationKind.readOnlyBlocked => t(
      TechnicianKeys.technicianJobReadOnly,
    ),
  };
}

String _evidenceCopy(UiStrings t, ItemAssessmentController controller) {
  final requirement = controller.evidenceRequirement;
  final parts = <String>[
    if (controller.photoCount < requirement.minPhotos)
      t(TechnicianKeys.technicianItemMorePhotosRequired, {
        'count': requirement.minPhotos - controller.photoCount,
      }),
    if (controller.videoCount < requirement.minVideos)
      t(TechnicianKeys.technicianItemMoreVideosRequired, {
        'count': requirement.minVideos - controller.videoCount,
      }),
    if (requirement.requiresDocument && controller.documentCount < 1)
      t(TechnicianKeys.technicianItemMoreDocsRequired, {'count': 1}),
  ];
  return parts.isEmpty
      ? t(TechnicianKeys.technicianSessionEvidenceRequired)
      : parts.join('\n');
}

/// Capture/validation failure copy (ported 1:1 from the legacy sheet).
String evidenceFailureCopy(UiStrings t, EvidenceValidationFailure failure) {
  return switch (failure) {
    EvidenceValidationFailure.tooShort => t(
      TechnicianKeys.technicianVideoTooShort,
    ),
    EvidenceValidationFailure.tooLong => t(
      TechnicianKeys.technicianVideoTooLong,
    ),
    EvidenceValidationFailure.tooLarge => t(
      TechnicianKeys.technicianFileTooLarge,
    ),
    EvidenceValidationFailure.resolutionTooLow => t(
      TechnicianKeys.technicianPhotoResolutionTooLow,
    ),
    EvidenceValidationFailure.unsupportedPhotoType => t(
      TechnicianKeys.technicianPhotoTypeUnsupported,
    ),
    EvidenceValidationFailure.unsupportedVideoType => t(
      TechnicianKeys.technicianVideoTypeUnsupported,
    ),
    EvidenceValidationFailure.unsupportedDocumentType => t(
      TechnicianKeys.technicianDocumentTypeUnsupported,
    ),
    EvidenceValidationFailure.cameraRequired => t(
      TechnicianKeys.technicianCameraRequired,
    ),
    EvidenceValidationFailure.durationUnavailable => t(
      TechnicianKeys.technicianVideoDurationUnavailable,
    ),
    EvidenceValidationFailure.duplicate => t(
      TechnicianKeys.technicianEvidenceDuplicate,
    ),
    EvidenceValidationFailure.empty ||
    EvidenceValidationFailure.invalidHash ||
    EvidenceValidationFailure.unsupportedType => t(
      TechnicianKeys.technicianEvidenceFailed,
    ),
  };
}

/// Server evidence-error copy (ported 1:1 from the legacy sheet).
String serverEvidenceErrorCopy(UiStrings t, Object error, String language) {
  if (error is AppFailure && error.code == 'DUPLICATE_EVIDENCE') {
    return t(TechnicianKeys.technicianEvidenceDuplicate);
  }
  final fields = fieldErrorsByCode(error);
  final message = fields.values
      .map((value) => value.messageFor(language))
      .where((value) => value.isNotEmpty)
      .join('\n');
  return message.isEmpty ? t(TechnicianKeys.technicianEvidenceFailed) : message;
}
