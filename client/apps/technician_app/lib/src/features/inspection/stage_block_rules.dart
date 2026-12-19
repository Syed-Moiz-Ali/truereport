import 'package:technician_app/src/inspection_models.dart';

import 'item_skip_state.dart';

/// TPL4-02: stage lookups for road-test safety. Stages are optional pinned
/// data, so every helper answers "not blocked" when the template has none -
/// a pre-TPL4 template behaves exactly as before.

/// The stage [item] belongs to: the served per-item code first, the stage's
/// own item list as fallback (old caches have no per-item stage fields).
ChecklistStage? stageForItem(Checklist checklist, ChecklistItem item) {
  final code = item.stageCode;
  if (code != null && code.isNotEmpty) {
    for (final stage in checklist.stages) {
      if (stage.code == code) {
        return stage;
      }
    }
  }
  for (final stage in checklist.stages) {
    if (stage.itemCodes.contains(item.itemCode)) {
      return stage;
    }
  }
  return null;
}

/// Mirrors the server rule: a stage is complete when every item assigned to
/// it has a final assessment - a skipped or unable item is not done (T-01).
bool isStageComplete(Checklist checklist, ChecklistStage stage) {
  for (final code in stage.itemCodes) {
    final assessment = checklist.item(code)?.assessment;
    if (assessment == null ||
        blockingNonInspectionResultCodes.contains(assessment.resultCode)) {
      return false;
    }
  }
  return true;
}

/// The prerequisite stage of [item] while it is not complete, else null.
/// An unknown prerequisite code can never complete, so it reports blocked.
ChecklistStage? blockingPrerequisiteOf(
  Checklist checklist,
  ChecklistItem item,
) {
  final stage = stageForItem(checklist, item);
  final prerequisite = stage?.prerequisiteStageCode;
  if (stage == null || prerequisite == null || prerequisite.isEmpty) {
    return null;
  }
  for (final candidate in checklist.stages) {
    if (candidate.code == prerequisite) {
      return isStageComplete(checklist, candidate) ? null : candidate;
    }
  }
  // Unknown prerequisite: it can never complete, so report it blocked and
  // name it by the stored code.
  return ChecklistStage(
    code: prerequisite,
    nameEn: prerequisite,
    nameAr: prerequisite,
    sortOrder: stage.sortOrder,
    itemCodes: const [],
  );
}

/// True when [item] sits in a stage whose prerequisite stage is not done.
bool isStageBlocked(Checklist checklist, ChecklistItem item) =>
    blockingPrerequisiteOf(checklist, item) != null;
