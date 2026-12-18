import 'package:technician_app/src/inspection_models.dart';

/// Evidence minimums per result (mirrors server `requirements()`:
/// a published rule is enforced exactly as written, including zero
/// minimums; only when no rule exists for the result does the default
/// apply — 2 photos for DEFECT_FOUND, 1 otherwise, never a video.
/// Moved from clean_shared (T4) so the controller chain stays
/// widget-free; clean_shared re-exports it. Split out of
/// item_assessment_logic (T-07) to respect the file cap.
class EvidenceRequirement {
  const EvidenceRequirement({
    required this.minPhotos,
    required this.minVideos,
    required this.requiredEvidenceType,
    required this.minNotesChars,
  });

  final int minPhotos;
  final int minVideos;
  final String? requiredEvidenceType;
  final int minNotesChars;

  bool get requiresDocument => requiredEvidenceType == 'DOCUMENT';

  /// Mirrors the server `requirements()` exactly (FIX.3/D-FF-03): matching
  /// published rules are enforced as written (zero minimums included);
  /// the default (2 photos for DEFECT_FOUND, else 1, never a video) only
  /// applies when no rule exists for the result.
  static EvidenceRequirement forResult(ChecklistItem item, String? resultCode) {
    var photos = 0;
    var videos = 0;
    var notes = 0;
    String? requiredType;
    var explicit = false;
    for (final rule in item.evidenceRules) {
      if (rule.resultCode != resultCode) {
        continue;
      }
      explicit = true;
      if (rule.minPhotos > photos) {
        photos = rule.minPhotos;
      }
      if (rule.minVideos > videos) {
        videos = rule.minVideos;
      }
      notes = rule.minNotesChars;
      requiredType = rule.requiredEvidenceType;
    }
    if (!explicit) {
      photos = resultCode == 'DEFECT_FOUND' ? 2 : 1;
    }
    return EvidenceRequirement(
      minPhotos: photos,
      minVideos: videos,
      requiredEvidenceType: requiredType,
      minNotesChars: notes,
    );
  }

  /// Count already captured for the configured required type.
  int countFor(
    String type, {
    required int photos,
    required int videos,
    required int documents,
  }) {
    return switch (type) {
      'PHOTO' => photos,
      'VIDEO' => videos,
      'DOCUMENT' => documents,
      _ => 0,
    };
  }
}
