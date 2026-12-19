import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/item_sync_state.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'job_format.dart';
import 'job_item_row.dart';
import 'job_section_tile.dart';
import 'item_skip_state.dart';
import 'stage_block_rules.dart';
import 'stage_blocked_line.dart';

/// T-10: stage-mode board data. The pinned checklist is grouped by stage in
/// served order; [selected] is the stage the board shows.
class JobStageBoardData {
  const JobStageBoardData({
    required this.sections,
    required this.selected,
    required this.items,
    required this.boardItems,
    required this.header,
  });

  final List<JobBoardSection> sections;
  final StageGroup selected;

  /// The selected stage's checklist items (tap targets).
  final List<ChecklistItem> items;

  /// The selected stage's rows, already presented for the item list.
  final List<JobBoardItem> boardItems;

  /// The stage header replacing the plain items section header.
  final Widget header;
}

/// T-10: builds the stage-mode board, or null when the pinned checklist has
/// no stages (the flat board then renders exactly as before).
///
/// Leftover items that no served stage covers force the flat board instead:
/// stage mode must never hide an item.
JobStageBoardData? buildJobStageBoard({
  required Checklist checklist,
  required String language,
  required String? selectedCode,
  required UiStrings t,
  required List<ReferenceRecord>? results,
  required Map<String, ItemSyncState> syncStates,
}) {
  final groups = stageGroupsOf(checklist);
  if (groups.isEmpty || groups.any((group) => group.stage == null)) {
    return null;
  }
  final selected =
      groups.where((group) => group.stage!.code == selectedCode).firstOrNull ??
      groups.where((group) => !group.complete).firstOrNull ??
      groups.first;
  final isAr = language == 'ar';
  final firstUnanswered = firstUnansweredIn(checklist.items);
  final nextInStage = firstUnansweredIn(selected.items);
  final highlightCode = nextInStage?.itemCode ?? firstUnanswered?.itemCode;

  final boardItems = <JobBoardItem>[
    for (var i = 0; i < selected.items.length; i++)
      _stageRow(
        checklist: checklist,
        item: selected.items[i],
        index: i + 1,
        highlightCode: highlightCode,
        isAr: isAr,
        language: language,
        t: t,
        results: results,
        syncState: syncStates[selected.items[i].itemCode],
      ),
  ];

  final reason = selected.blockedReason;
  final extraReasons = selected.blockedItems.length - 1;
  return JobStageBoardData(
    sections: [
      for (final group in groups)
        JobBoardSection(
          code: group.stage!.code,
          title: group.stage!.nameFor(language),
          done: group.answered,
          total: group.total,
          selected: group.stage!.code == selected.stage!.code,
          blocked: group.blocked,
          prerequisiteTitle: group.prerequisite?.nameFor(language),
        ),
    ],
    selected: selected,
    items: selected.items,
    boardItems: boardItems,
    header: JobStageHeader(
      title: selected.stage!.nameFor(language),
      done: selected.answered,
      total: selected.total,
      blocked: selected.blocked,
      prerequisiteTitle: selected.prerequisite?.nameFor(language),
      blockedReason: reason == null
          ? null
          : (extraReasons > 0 ? '$reason +$extraReasons' : reason),
    ),
  );
}

/// True when the served assessment is a recorded block (skipped/unable).
bool isRecordedBlock(ChecklistItem item) =>
    blockingNonInspectionResultCodes.contains(item.assessment?.resultCode);

JobBoardItem _stageRow({
  required Checklist checklist,
  required ChecklistItem item,
  required int index,
  required String? highlightCode,
  required bool isAr,
  required String language,
  required UiStrings t,
  required List<ReferenceRecord>? results,
  required ItemSyncState? syncState,
}) {
  final recorded = isRecordedBlock(item);
  final prerequisite = blockingPrerequisiteOf(checklist, item);
  final blocked = recorded || prerequisite != null;
  final reason = item.assessment?.reasonCode?.trim();
  return jobBoardItem(
    item: item,
    index: index,
    highlightCode: highlightCode,
    isAr: isAr,
    t: t,
    results: results,
    syncState: syncState,
    blocked: blocked,
    blockedReason: !blocked
        ? null
        : (reason != null && reason.isNotEmpty
              ? reason
              : prerequisite?.nameFor(language)),
  );
}

/// T-10: header of the selected stage group - stage name (active language),
/// done/total count, and the blocked summary with its reason.
class JobStageHeader extends StatelessWidget {
  const JobStageHeader({
    required this.title,
    required this.done,
    required this.total,
    this.blocked = false,
    this.prerequisiteTitle,
    this.blockedReason,
    super.key,
  });

  final String title;
  final int done;
  final int total;
  final bool blocked;
  final String? prerequisiteTitle;
  final String? blockedReason;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final complete = total > 0 && done >= total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: type.panelTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: TorqueTokens.s8),
            Semantics(
              label: t(TechnicianKeys.technicianBayItemsOf, {
                'done': '$done',
                'total': '$total',
              }),
              excludeSemantics: true,
              child: TorqueStatusChip(
                label: '$done/$total',
                tone: blocked
                    ? TorqueStatusTone.blocked
                    : complete
                    ? TorqueStatusTone.done
                    : TorqueStatusTone.pending,
              ),
            ),
          ],
        ),
        if (blocked) ...[
          const SizedBox(height: TorqueTokens.s8),
          StageBlockedLine(
            prerequisiteTitle: prerequisiteTitle,
            reason: blockedReason,
          ),
        ],
      ],
    );
  }
}
