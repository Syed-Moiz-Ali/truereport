import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/features/inspection/stage_block_rules.dart';
import 'package:technician_app/src/inspection_models.dart';

import '../support/fixtures.dart' as fixtures;

void main() {
  Checklist withStages(Checklist base, List<ChecklistStage> stages) =>
      Checklist(
        job: base.job,
        pinned: base.pinned,
        categories: base.categories,
        items: base.items,
        progress: base.progress,
        serverRevision: base.serverRevision,
        stages: stages,
      );

  test('un-staged templates are never blocked', () {
    final base = fixtures.checklist();
    expect(stageForItem(base, base.items.first), isNull);
    expect(isStageBlocked(base, base.items.first), isFalse);
  });

  test('an incomplete prerequisite blocks, a finished one does not', () {
    final base = fixtures.checklist();
    final pre = base.items[0];
    final road = base.items[1];
    final stages = <ChecklistStage>[
      ChecklistStage(
        code: 'pre',
        nameEn: 'Pre-drive',
        nameAr: 'قبل القيادة',
        sortOrder: 0,
        itemCodes: [pre.itemCode],
      ),
      ChecklistStage(
        code: 'road',
        nameEn: 'Road test',
        nameAr: 'اختبار الطريق',
        sortOrder: 1,
        itemCodes: [road.itemCode],
        prerequisiteStageCode: 'pre',
      ),
    ];

    var checklist = withStages(base, stages);
    expect(isStageBlocked(checklist, road), isTrue);
    expect(blockingPrerequisiteOf(checklist, road)?.code, 'pre');
    expect(
      isStageBlocked(checklist, pre),
      isFalse,
      reason: 'pre has no prerequisite',
    );

    checklist = withStages(
      fixtures.checklist(
        assessments: {
          pre.itemCode: fixtures.assessment(
            itemCode: pre.itemCode,
            resultCode: 'NO_ISSUE_OBSERVED',
          ),
        },
      ),
      stages,
    );
    expect(isStageBlocked(checklist, road), isFalse);

    // A skipped/unable item is not done (T-01), so the stage stays blocked.
    checklist = withStages(
      fixtures.checklist(
        assessments: {
          pre.itemCode: fixtures.assessment(
            itemCode: pre.itemCode,
            resultCode: 'COULD_NOT_VERIFY',
          ),
        },
      ),
      stages,
    );
    expect(isStageBlocked(checklist, road), isTrue);
  });

  test('an unknown prerequisite can never complete', () {
    final base = fixtures.checklist();
    final road = base.items.first;
    final checklist = withStages(base, [
      ChecklistStage(
        code: 'road',
        nameEn: 'Road test',
        nameAr: '',
        sortOrder: 0,
        itemCodes: [road.itemCode],
        prerequisiteStageCode: 'ghost',
      ),
    ]);
    expect(isStageBlocked(checklist, road), isTrue);
    expect(blockingPrerequisiteOf(checklist, road)?.nameEn, 'ghost');
  });
}
