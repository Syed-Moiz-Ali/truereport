/// T-10: stage grouping of the pinned technician checklist - order, counts,
/// prerequisite state, recorded blocks and the flat fallback.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/job_stage_view.dart';
import 'package:technician_app/src/features/inspection/stage_block_rules.dart';
import 'package:technician_app/src/inspection_models.dart';

import '../support/fixtures.dart' as fixtures;

List<String> _codes() => [
  for (final item in fixtures.inspectionItems()) item.itemCode,
];

/// pre (0) = items 0-9, road (1, requires pre) = 10-19, post (2) = 20-29.
List<ChecklistStage> _stages() {
  final codes = _codes();
  return [
    ChecklistStage(
      code: 'pre',
      nameEn: 'Pre-drive',
      nameAr: 'قبل القيادة',
      sortOrder: 0,
      itemCodes: codes.sublist(0, 10),
    ),
    ChecklistStage(
      code: 'road',
      nameEn: 'Road test',
      nameAr: 'اختبار الطريق',
      sortOrder: 1,
      itemCodes: codes.sublist(10, 20),
      prerequisiteStageCode: 'pre',
    ),
    ChecklistStage(
      code: 'post',
      nameEn: 'Post-drive',
      nameAr: 'بعد القيادة',
      sortOrder: 2,
      itemCodes: codes.sublist(20),
    ),
  ];
}

void main() {
  test('un-staged templates produce no groups', () {
    expect(stageGroupsOf(fixtures.checklist()), isEmpty);
  });

  test('groups follow sortOrder even when served out of order', () {
    final stages = _stages();
    final checklist = fixtures.checklist(
      stages: [stages[2], stages[0], stages[1]],
    );
    expect(stageGroupsOf(checklist).map((g) => g.stage!.code), [
      'pre',
      'road',
      'post',
    ]);
    expect(
      orderedStages([stages[2], stages[0], stages[1]]).map((s) => s.code),
      ['pre', 'road', 'post'],
    );
  });

  test('equal sortOrder keeps the served sequence', () {
    const a = ChecklistStage(
      code: 'a',
      nameEn: 'A',
      nameAr: '',
      sortOrder: 0,
      itemCodes: [],
    );
    const b = ChecklistStage(
      code: 'b',
      nameEn: 'B',
      nameAr: '',
      sortOrder: 0,
      itemCodes: [],
    );
    expect(orderedStages([a, b]).map((s) => s.code), ['a', 'b']);
    expect(orderedStages([b, a]).map((s) => s.code), ['b', 'a']);
  });

  test('stage counts partition the header progress; blocks are flagged', () {
    final stages = _stages();
    final codes = _codes();
    final checklist = fixtures.checklist(
      stages: stages,
      assessments: {
        codes[0]: fixtures.assessment(itemCode: codes[0]),
        codes[1]: fixtures.assessment(
          itemCode: codes[1],
          resultCode: 'NOT_APPLICABLE',
        ),
        codes[2]: fixtures.assessment(
          itemCode: codes[2],
          resultCode: 'COULD_NOT_VERIFY',
          reasonCode: 'VEHICLE_UNSAFE',
        ),
        codes[3]: fixtures.assessment(
          itemCode: codes[3],
          resultCode: 'NOT_CHECKED',
        ),
      },
      // The server counts every served result, blocked states included.
      completed: 4,
    );
    final groups = stageGroupsOf(checklist);
    final pre = groups.firstWhere((g) => g.stage!.code == 'pre');
    expect(pre.total, 10);
    expect(pre.answered, 4);
    expect(pre.blockedItems.map((i) => i.itemCode), [codes[2], codes[3]]);
    expect(pre.blockedReason, 'VEHICLE_UNSAFE');
    expect(pre.complete, isFalse);
    // The parts sum to the header's progress counter - no contradictory
    // numbers between the stage chips and the board header.
    expect(
      groups.fold<int>(0, (sum, group) => sum + group.answered),
      checklist.progress.completed,
    );
  });

  test('an incomplete prerequisite blocks the next stage until finished', () {
    final stages = _stages();
    var checklist = fixtures.checklist(stages: stages);
    var road = stageGroupsOf(checklist)
        .firstWhere((g) => g.stage!.code == 'road');
    expect(road.prerequisite?.code, 'pre');
    expect(road.blocked, isTrue);
    expect(isStageBlocked(checklist, road.items.first), isTrue);

    final codes = _codes();
    checklist = fixtures.checklist(
      stages: stages,
      assessments: {
        for (final code in codes.sublist(0, 10))
          code: fixtures.assessment(itemCode: code),
      },
    );
    road = stageGroupsOf(checklist).firstWhere((g) => g.stage!.code == 'road');
    expect(road.prerequisite, isNull);
    expect(road.blocked, isFalse);
    expect(isStageBlocked(checklist, road.items.first), isFalse);
  });

  test('stages survive the offline cache round-trip', () {
    final staged = fixtures.checklist(stages: _stages());
    final restored = Checklist.fromJson(staged.toJson());
    expect(restored.stages.map((s) => s.code), ['pre', 'road', 'post']);
    expect(restored.stages[1].prerequisiteStageCode, 'pre');
    expect(restored.items[10].stageCode, 'road');
    expect(restored.items[10].stageOrder, 1);
  });

  test('items no served stage covers stay in a trailing unassigned group', () {
    final stages = _stages();
    final checklist = fixtures.checklist(stages: [stages.first]);
    final groups = stageGroupsOf(checklist);
    expect(groups.first.stage!.code, 'pre');
    expect(groups.last.stage, isNull);
    expect(groups.last.items, hasLength(20));
    // The board refuses stage mode rather than hiding those items.
    expect(
      buildJobStageBoard(
        checklist: checklist,
        language: 'en',
        selectedCode: null,
        t: UiStrings.empty,
        results: null,
        syncStates: const {},
      ),
      isNull,
    );
  });

  group('buildJobStageBoard', () {
    JobStageBoardData? build(Checklist checklist, {String? selectedCode}) =>
        buildJobStageBoard(
          checklist: checklist,
          language: 'en',
          selectedCode: selectedCode,
          t: UiStrings.empty,
          results: null,
          syncStates: const {},
        );

    test('null without stages: the flat board is unchanged', () {
      expect(build(fixtures.checklist()), isNull);
    });

    test('defaults to the first incomplete stage and serves its items', () {
      final stages = _stages();
      final codes = _codes();
      final checklist = fixtures.checklist(
        stages: stages,
        assessments: {
          for (final code in codes.sublist(0, 10))
            code: fixtures.assessment(itemCode: code),
        },
      );
      final board = build(checklist)!;
      expect(board.selected.stage!.code, 'road');
      expect(board.sections.map((s) => s.code), ['pre', 'road', 'post']);
      expect(board.sections.first.done, 10);
      expect(board.sections.first.total, 10);
      expect(board.sections.first.complete, isTrue);
      expect(board.sections[1].blocked, isFalse);
      expect(board.items.map((i) => i.itemCode), codes.sublist(10, 20));
      expect(board.boardItems, hasLength(10));
    });

    test('an explicit selection wins and keeps blocked sections honest', () {
      final stages = _stages();
      final board = build(
        fixtures.checklist(stages: [stages[2], stages[1], stages[0]]),
        selectedCode: 'road',
      )!;
      expect(board.selected.stage!.code, 'road');
      expect(board.sections[1].selected, isTrue);
      // pre is incomplete, so road is blocked and its rows say why.
      expect(board.sections[1].blocked, isTrue);
      expect(board.sections[1].prerequisiteTitle, 'Pre-drive');
      expect(board.boardItems.first.blockedReason, 'Pre-drive');
    });
  });
}
