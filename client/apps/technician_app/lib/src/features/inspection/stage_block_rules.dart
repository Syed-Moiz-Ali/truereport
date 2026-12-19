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

/// The prerequisite stage of [stage] while it is not complete, else null.
/// An unknown prerequisite code can never complete, so it reports blocked
/// and is named by the stored code.
ChecklistStage? blockingPrerequisiteOfStage(
  Checklist checklist,
  ChecklistStage stage,
) {
  final prerequisite = stage.prerequisiteStageCode;
  if (prerequisite == null || prerequisite.isEmpty) {
    return null;
  }
  for (final candidate in checklist.stages) {
    if (candidate.code == prerequisite) {
      return isStageComplete(checklist, candidate) ? null : candidate;
    }
  }
  return ChecklistStage(
    code: prerequisite,
    nameEn: prerequisite,
    nameAr: prerequisite,
    sortOrder: stage.sortOrder,
    itemCodes: const [],
  );
}

/// The prerequisite stage of [item] while it is not complete, else null.
ChecklistStage? blockingPrerequisiteOf(
  Checklist checklist,
  ChecklistItem item,
) {
  final stage = stageForItem(checklist, item);
  return stage == null ? null : blockingPrerequisiteOfStage(checklist, stage);
}

/// True when [item] sits in a stage whose prerequisite stage is not done.
bool isStageBlocked(Checklist checklist, ChecklistItem item) =>
    blockingPrerequisiteOf(checklist, item) != null;

/// One stage of the pinned checklist as the board displays it: its items in
/// served order plus the counts and block state a header needs.
///
/// [stage] is null for items the served stages do not cover (old caches or
/// inconsistent data) - they stay in the list, never silently dropped.
class StageGroup {
  const StageGroup({
    required this.stage,
    required this.items,
    required this.answered,
    required this.blockedItems,
    required this.prerequisite,
  });

  final ChecklistStage? stage;
  final List<ChecklistItem> items;

  /// Items with a served result. Matches the board header's progress
  /// counter, so the stage counts partition to the same total.
  final int answered;

  /// Items recorded as a block (`NOT_CHECKED` / `COULD_NOT_VERIFY`).
  final List<ChecklistItem> blockedItems;

  /// The prerequisite stage while it is incomplete, else null.
  final ChecklistStage? prerequisite;

  int get total => items.length;

  /// Every item answered and none recorded as a block.
  bool get complete => total > 0 && answered >= total && blockedItems.isEmpty;
  bool get blocked => prerequisite != null || blockedItems.isNotEmpty;

  /// First recorded block reason (code or free text), null when none.
  String? get blockedReason {
    for (final item in blockedItems) {
      final reason = item.assessment?.reasonCode?.trim();
      if (reason != null && reason.isNotEmpty) return reason;
    }
    return null;
  }
}

/// Stages in served order. `sortOrder` is authoritative; equal orders keep
/// the served sequence (Dart's sort is not stable, so the index breaks ties).
List<ChecklistStage> orderedStages(List<ChecklistStage> stages) {
  final indexed =
      [for (var i = 0; i < stages.length; i++) (index: i, stage: stages[i])]
        ..sort((a, b) {
          final byOrder = a.stage.sortOrder.compareTo(b.stage.sortOrder);
          return byOrder != 0 ? byOrder : a.index.compareTo(b.index);
        });
  return [for (final entry in indexed) entry.stage];
}

/// T-10: the pinned checklist grouped by stage in served order. Empty when
/// the template has no stages, so callers keep the flat display.
List<StageGroup> stageGroupsOf(Checklist checklist) {
  if (checklist.stages.isEmpty) return const <StageGroup>[];
  final stages = orderedStages(checklist.stages);
  final byStage = <String, List<ChecklistItem>>{
    for (final stage in stages) stage.code: <ChecklistItem>[],
  };
  final unassigned = <ChecklistItem>[];
  for (final item in checklist.items) {
    final stage = stageForItem(checklist, item);
    final bucket = stage == null ? null : byStage[stage.code];
    (bucket ?? unassigned).add(item);
  }
  final groups = <StageGroup>[
    for (final stage in stages) _group(checklist, stage, byStage[stage.code]!),
    if (unassigned.isNotEmpty) _group(checklist, null, unassigned),
  ];
  return groups;
}

StageGroup _group(
  Checklist checklist,
  ChecklistStage? stage,
  List<ChecklistItem> items,
) {
  var answered = 0;
  final blocked = <ChecklistItem>[];
  for (final item in items) {
    final code = item.assessment?.resultCode;
    if (code == null) continue;
    answered += 1;
    if (blockingNonInspectionResultCodes.contains(code)) {
      blocked.add(item);
    }
  }
  return StageGroup(
    stage: stage,
    items: items,
    answered: answered,
    blockedItems: blocked,
    prerequisite: stage == null
        ? null
        : blockingPrerequisiteOfStage(checklist, stage),
  );
}
