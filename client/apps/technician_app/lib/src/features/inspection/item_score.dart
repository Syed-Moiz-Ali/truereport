import 'package:technician_app/src/inspection_models.dart';

import 'item_skip_state.dart';

/// T-03 score consistency rule (client half).
///
/// The server stays authoritative: at assessment save it resolves a null
/// score to the selected result's score-band default, else the measurement
/// suggestion, else the approved per-result default (`defaultScore` in
/// `TechnicianInspectionService`). The client mirrors that exact resolution
/// here so the payload always carries the number the server would store
/// (no null-vs-default mismatch) and the sheet can refuse a cleared score
/// on a banded result instead of letting the server silently replace it.
/// Any future server change to this order must land here too.

/// The configured score band for a result, if any (server `scoreBand`).
ScoreBand? scoreBandForResult(ChecklistItem item, String? resultCode) {
  for (final band in item.scoreBands) {
    if (band.resultCode == resultCode) {
      return band;
    }
  }
  return null;
}

/// Approved per-result defaults (server `defaultScore`): 100 pass,
/// 70 attention, 40 defect; every other result resolves to null.
int? defaultScoreForResult(String? resultCode) => switch (resultCode) {
  'NO_ISSUE_OBSERVED' => 100,
  'ATTENTION_RECOMMENDED' => 70,
  'DEFECT_FOUND' => 40,
  _ => null,
};

/// The score the server would store for this save, in the server's order:
/// non-inspection states carry none, a score band wins (a submitted value
/// inside the band is kept, null becomes the band default), then the
/// measurement suggestion, then the per-result default. Out-of-band
/// submitted values are returned unchanged - both sides reject them.
int? resolveAssessmentScore({
  required String? resultCode,
  required ScoreBand? scoreBand,
  required int? submittedScore,
  int? measurementSuggestedScore,
}) {
  if (isNonInspectionResult(resultCode)) {
    return null;
  }
  if (scoreBand != null) {
    return submittedScore ?? scoreBand.defaultScore;
  }
  if (submittedScore != null) {
    return submittedScore;
  }
  return measurementSuggestedScore ?? defaultScoreForResult(resultCode);
}
