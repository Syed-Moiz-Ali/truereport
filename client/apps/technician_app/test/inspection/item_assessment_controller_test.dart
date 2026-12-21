/// Pure controller tests (T4): no widgets pumped. Validation matrix,
/// result-switch pruning, payload equivalence with the legacy builder,
/// and the offline save path.
library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/item_validation.dart';
import 'package:technician_app/src/features/inspection/item_assessment_controller.dart';
import 'package:technician_app/src/features/inspection/item_assessment_logic.dart';
import 'package:technician_app/src/features/inspection/item_payload.dart';
import 'package:technician_app/src/features/inspection/item_skip_actions.dart';
import 'package:technician_app/src/features/inspection/item_skip_state.dart';
import 'package:technician_app/src/inspection_models.dart';

import 'support/item_sheet_fixture.dart';

ChecklistItem _brakesItem({Assessment? assessment, int minPhotos = 0}) =>
    itemSheetChecklist(
      assessment: assessment,
      minPhotos: minPhotos,
    ).items.firstWhere((i) => i.labelEn == 'Brake lines and hoses');

Evidence _evidence(String type, String id) => Evidence(
  id: id,
  jobId: 'job-1',
  itemCode: 'item-1',
  type: type,
  status: 'RECEIVED',
  mime: type == 'PHOTO' ? 'image/jpeg' : 'video/mp4',
  bytes: 100,
  sha256: 'sha-$id',
  capturedAt: '2026-12-01T09:00:00Z',
  captureSource: 'CAMERA',
  deviceId: 'dev-1',
  width: 800,
  height: 600,
  durationMs: null,
  captionEn: null,
  captionAr: null,
  posterAvailable: false,
  qualityStatus: null,
  contentUrl: null,
  createdAt: '2026-12-01T09:00:00Z',
);

ItemAssessmentController _freshController({
  ChecklistItem? item,
  bool readOnly = false,
  AssessmentSaver? saver,
  OfflineAssessmentQueuer? queuer,
}) => seedItemAssessmentController(
  item: item ?? _brakesItem(),
  readOnly: readOnly,
  saver: saver,
  queuer: queuer,
  nowMillis: () => 1234567890,
  idempotencyKeyFactory: () => 'test-key',
);

void _satisfyEvidenceAndMeasurement(ItemAssessmentController c) {
  c.setMeasurement(null, 2);
  c.setEvidence([
    _evidence('PHOTO', 'ev-1'),
    _evidence('PHOTO', 'ev-2'),
    _evidence('VIDEO', 'ev-3'),
  ]);
}

void main() {
  group('validation matrix', () {
    test('no result -> resultRequired only, cannot save', () {
      final c = _freshController();
      expect(c.canSave, isFalse);
      expect(c.firstIssue?.kind, ItemValidationKind.resultRequired);
      expect(c.validationIssues, hasLength(1));
    });

    test('DEFECT without measurement/severity/evidence reports in order', () {
      final c = _freshController()..selectResult('DEFECT_FOUND');
      final kinds = c.validationIssues.map((i) => i.kind).toList();
      expect(kinds, [
        ItemValidationKind.measurementRequired,
        ItemValidationKind.evidenceRequired,
        ItemValidationKind.issueFieldRequired,
      ]);
      expect(c.validationIssues.last.fieldCode, 'SEVERITY');
    });

    test('measurement + severity + evidence satisfies the form', () {
      final c = _freshController()..selectResult('DEFECT_FOUND');
      _satisfyEvidenceAndMeasurement(c);
      c.setOptionValue('SEVERITY', null, 'MAJOR');
      expect(c.validationIssues, isEmpty);
      expect(c.canSave, isTrue);
    });

    test('score outside band blocks save', () {
      final c = _freshController()..selectResult('DEFECT_FOUND');
      _satisfyEvidenceAndMeasurement(c);
      c.setOptionValue('SEVERITY', null, 'MAJOR');
      c.setScore(90);
      expect(
        c.validationIssues.map((i) => i.kind),
        contains(ItemValidationKind.scoreOutOfRange),
      );
      expect(c.canSave, isFalse);
    });

    test('evidence minimums gate save until satisfied', () {
      final c = _freshController()..selectResult('DEFECT_FOUND');
      c.setMeasurement(null, 2);
      c.setOptionValue('SEVERITY', null, 'MAJOR');
      expect(c.evidenceSatisfied, isFalse);
      expect(
        c.validationIssues.map((i) => i.kind),
        contains(ItemValidationKind.evidenceRequired),
      );
      c.addEvidence(_evidence('PHOTO', 'ev-1'));
      expect(c.evidenceSatisfied, isFalse);
      c.addEvidence(_evidence('PHOTO', 'ev-2'));
      c.addEvidence(_evidence('VIDEO', 'ev-3'));
      expect(c.evidenceSatisfied, isTrue);
      expect(c.canSave, isTrue);
    });

    test('resultRequired copy depends on bands (T4b A3)', () {
      final t = UiStrings.fromMessages(const {
        'assessmentRequired': 'Choose a result first',
        'technicianChooseResultOrReading': 'Choose a result or enter a reading',
      });
      final withBands = _freshController();
      expect(
        validationIssueCopy(t, withBands.firstIssue!, withBands),
        'Choose a result or enter a reading',
      );
      final base = _brakesItem();
      final noBands = _freshController(
        item: ChecklistItem(
          itemCode: base.itemCode,
          itemVersionId: base.itemVersionId,
          categoryCode: base.categoryCode,
          sortOrder: base.sortOrder,
          labelEn: base.labelEn,
          labelAr: base.labelAr,
          instructionEn: base.instructionEn,
          instructionAr: base.instructionAr,
          standardSpecEn: base.standardSpecEn,
          standardSpecAr: base.standardSpecAr,
          measurementUnit: base.measurementUnit,
          sensorTool: base.sensorTool,
          safetyCritical: base.safetyCritical,
          multiPoint: base.multiPoint,
          multiPointIndexes: base.multiPointIndexes,
          allowFreeTextNote: base.allowFreeTextNote,
          noteRequirement: base.noteRequirement,
          resultOptions: base.resultOptions,
          scoreBands: base.scoreBands,
          evidenceRules: base.evidenceRules,
          issueFields: base.issueFields,
          measurementBands: const [],
          assessment: null,
        ),
      );
      expect(
        validationIssueCopy(t, noBands.firstIssue!, noBands),
        'Choose a result first',
      );
    });

    test('read-only blocks save with readOnlyBlocked', () {
      final c = _freshController(
        item: _brakesItem(assessment: itemSheetSavedDefectAssessment()),
        readOnly: true,
      );
      expect(c.canSave, isFalse);
      expect(c.firstIssue?.kind, ItemValidationKind.readOnlyBlocked);
    });
  });

  group('result switching', () {
    test('clears incompatible severity, keeps compatible values', () {
      final c = _freshController()..selectResult('DEFECT_FOUND');
      c.setOptionValue('SEVERITY', null, 'MAJOR');
      expect(c.severityCode, 'MAJOR');

      c.selectResult('ATTENTION_RECOMMENDED');
      // MAJOR pruned; the single remaining offered option (MINOR)
      // auto-selects, matching legacy behaviour.
      expect(c.severityCode, 'MINOR');
      c.selectResult('NO_ISSUE_OBSERVED');
      // Unfiltered options for other results: MINOR stays valid.
      expect(c.severityCode, 'MINOR');
    });

    test('single offered severity auto-selects on DEFECT', () {
      final item = _brakesItem();
      final single = ChecklistItem(
        itemCode: item.itemCode,
        itemVersionId: item.itemVersionId,
        categoryCode: item.categoryCode,
        sortOrder: item.sortOrder,
        labelEn: item.labelEn,
        labelAr: item.labelAr,
        instructionEn: item.instructionEn,
        instructionAr: item.instructionAr,
        standardSpecEn: item.standardSpecEn,
        standardSpecAr: item.standardSpecAr,
        measurementUnit: item.measurementUnit,
        sensorTool: item.sensorTool,
        safetyCritical: item.safetyCritical,
        multiPoint: item.multiPoint,
        multiPointIndexes: item.multiPointIndexes,
        allowFreeTextNote: item.allowFreeTextNote,
        noteRequirement: item.noteRequirement,
        resultOptions: item.resultOptions,
        scoreBands: item.scoreBands,
        evidenceRules: item.evidenceRules,
        issueFields: const [
          IssueField(
            fieldCode: 'SEVERITY',
            labelEn: 'Severity',
            labelAr: 'Severity',
            inputType: 'SELECT',
            optionSetCode: null,
            allowedOptionCodes: [],
            required: false,
            requiredForStatuses: ['DEFECT_FOUND'],
            minValue: null,
            maxValue: null,
            decimalPlaces: null,
            unitSetCode: null,
            dependsOnFieldCode: null,
            dependsOnValueCode: null,
            allowMultiple: false,
            allowFreeText: false,
            sortOrder: 1,
            options: [
              IssueOption(
                code: 'MAJOR',
                labelEn: 'Major',
                labelAr: 'Major',
                sortOrder: 1,
              ),
            ],
          ),
        ],
        measurementBands: item.measurementBands,
        assessment: null,
      );
      final c = _freshController(item: single)..selectResult('DEFECT_FOUND');
      expect(c.severityCode, 'MAJOR');
    });
  });

  group('notes rules', () {
    ChecklistItem variant({
      required String noteRequirement,
      required int minNotesChars,
      bool allowFreeTextNote = false,
    }) {
      final base = _brakesItem();
      return ChecklistItem(
        itemCode: base.itemCode,
        itemVersionId: base.itemVersionId,
        categoryCode: base.categoryCode,
        sortOrder: base.sortOrder,
        labelEn: base.labelEn,
        labelAr: base.labelAr,
        instructionEn: base.instructionEn,
        instructionAr: base.instructionAr,
        standardSpecEn: base.standardSpecEn,
        standardSpecAr: base.standardSpecAr,
        measurementUnit: base.measurementUnit,
        sensorTool: base.sensorTool,
        safetyCritical: base.safetyCritical,
        multiPoint: base.multiPoint,
        multiPointIndexes: base.multiPointIndexes,
        allowFreeTextNote: allowFreeTextNote,
        noteRequirement: noteRequirement,
        resultOptions: base.resultOptions,
        scoreBands: base.scoreBands,
        evidenceRules: [
          EvidenceRule(
            resultCode: 'DEFECT_FOUND',
            minPhotos: 0,
            minVideos: 0,
            minNotesChars: minNotesChars,
            requiredEvidenceType: null,
          ),
        ],
        issueFields: base.issueFields,
        measurementBands: base.measurementBands,
        assessment: null,
      );
    }

    ItemAssessmentController satisfied(ChecklistItem item) {
      final c = _freshController(item: item)..selectResult('DEFECT_FOUND');
      _satisfyEvidenceAndMeasurement(c);
      c.setOptionValue('SEVERITY', null, 'MAJOR');
      return c;
    }

    test('REQUIRED note blocks save; short note reports tooShort', () {
      final c = satisfied(
        variant(
          noteRequirement: 'REQUIRED',
          minNotesChars: 10,
          allowFreeTextNote: true,
        ),
      );
      expect(c.notesVisible, isTrue);
      expect(
        c.validationIssues.map((i) => i.kind),
        contains(ItemValidationKind.noteRequired),
      );
      c.setCurrentNote('short');
      expect(
        c.validationIssues.map((i) => i.kind),
        contains(ItemValidationKind.noteTooShort),
      );
      c.setCurrentNote('a long enough note');
      expect(c.canSave, isTrue);
      expect(c.buildRequest().notesEn, 'a long enough note');
      expect(c.buildRequest().notesAr, isNull);
    });

    test('seeded notes stripped from payload when free text not allowed', () {
      final c = _freshController(
        item: _brakesItem(
          assessment: itemSheetSavedDefectAssessment(notesEn: 'seeded note'),
        ),
      );
      // BRAKES fixture: allowFreeTextNote=false — server would 422.
      expect(c.notesVisible, isFalse);
      expect(c.buildRequest().notesEn, isNull);
      expect(c.buildRequest().notesAr, isNull);
    });

    test('NONE hides notes when free text disallowed, never blocks', () {
      final c = satisfied(variant(noteRequirement: 'NONE', minNotesChars: 10));
      expect(c.notesVisible, isFalse);
      expect(c.canSave, isTrue);
    });

    test('NONE with free text allowed shows field; minChars enforced', () {
      final c = satisfied(
        variant(
          noteRequirement: 'NONE',
          minNotesChars: 10,
          allowFreeTextNote: true,
        ),
      );
      expect(c.notesVisible, isTrue);
      expect(
        c.validationIssues.map((i) => i.kind),
        contains(ItemValidationKind.noteTooShort),
      );
      c.setCurrentNote('a long enough note');
      expect(c.canSave, isTrue);
    });

    test('Arabic slot writes notesAr only', () {
      final c = satisfied(
        variant(
          noteRequirement: 'OPTIONAL',
          minNotesChars: 0,
          allowFreeTextNote: true,
        ),
      );
      c.noteLanguage = 'ar';
      c.setCurrentNote('ملاحظة');
      final request = c.buildRequest();
      expect(request.notesAr, 'ملاحظة');
      expect(request.notesEn, isNull);
    });
  });

  group('payload equivalence', () {
    test('fresh DEFECT payload matches the legacy builder exactly', () {
      final c = _freshController()..selectResult('DEFECT_FOUND');
      c.setOptionValue('SEVERITY', null, 'MAJOR');
      c.setTextValue('LOCATION', null, 'Front left wheel well');
      c.setMeasurement(null, 2);

      final expected = buildAssessmentRequest(
        item: c.item,
        resultCode: 'DEFECT_FOUND',
        score: 30,
        severityCode: 'MAJOR',
        notesEn: null,
        notesAr: null,
        clientRevision: 1234567890,
        issueValues: const [
          IssueValue(
            fieldCode: 'SEVERITY',
            valueIndex: null,
            optionValueCode: 'MAJOR',
            numericValue: null,
            unitCode: null,
            textValue: null,
          ),
          IssueValue(
            fieldCode: 'LOCATION',
            valueIndex: null,
            optionValueCode: null,
            numericValue: null,
            unitCode: null,
            textValue: 'Front left wheel well',
          ),
        ],
        measurements: const [
          Measurement(
            fieldCode: 'MEASUREMENT',
            valueIndex: null,
            numericValue: 2,
            unitCode: 'mm',
          ),
        ],
      );

      expect(c.buildRequest().toJson(), expected.toJson());
    });

    test('saved assessment seeds state and re-saves with baseVersion 1', () {
      final c = _freshController(
        item: _brakesItem(assessment: itemSheetSavedDefectAssessment()),
      );
      expect(c.selectedResultCode, 'DEFECT_FOUND');
      expect(c.severityCode, 'MAJOR');
      expect(c.textValues['LOCATION']?[null], 'Front left wheel well');
      expect(c.score, 30);

      c.setMeasurement(null, 2);
      final request = c.buildRequest();
      expect(request.baseVersion, 1);
      expect(request.severityCode, 'MAJOR');
      expect(request.measurements.single.numericValue, 2);
    });
  });

  group('save paths', () {
    ItemAssessmentController satisfied({
      required AssessmentSaver saver,
      OfflineAssessmentQueuer? queuer,
    }) {
      final c = _freshController(saver: saver, queuer: queuer)
        ..selectResult('DEFECT_FOUND');
      _satisfyEvidenceAndMeasurement(c);
      c.setOptionValue('SEVERITY', null, 'MAJOR');
      return c;
    }

    test('online save succeeds and disarms autosave', () async {
      AssessmentRequest? sent;
      String? sentKey;
      final c = satisfied(
        saver: (request, key) async {
          sent = request;
          sentKey = key;
          return itemSheetSavedDefectAssessment();
        },
      );
      expect(c.autoSaveArmed, isTrue);
      final outcome = await c.save();
      expect(outcome, isA<ItemSaveSuccess>());
      expect((outcome as ItemSaveSuccess).offline, isFalse);
      expect(sent?.resultCode, 'DEFECT_FOUND');
      expect(sentKey, 'test-key');
      expect(c.busy, isFalse);
      expect(c.autoSaveArmed, isFalse);
      expect(c.lastSavedAt, isNotNull);
      expect(c.savedOffline, isFalse);
    });

    test(
      'network failure queues offline and reports offline success',
      () async {
        AssessmentRequest? queued;
        final c = satisfied(
          saver: (request, key) async => throw const AppFailure(
            code: 'NETWORK',
            messageKey: 'error.network',
          ),
          queuer: (request) async => queued = request,
        );
        final outcome = await c.save();
        expect(outcome, isA<ItemSaveSuccess>());
        expect((outcome as ItemSaveSuccess).offline, isTrue);
        expect(queued?.resultCode, 'DEFECT_FOUND');
        expect(c.savedOffline, isTrue);
        expect(c.lastSavedAt, isNotNull);
      },
    );

    test('offline queue throw does not leak busy', () async {
      final c = satisfied(
        saver: (request, key) async => throw const AppFailure(
          code: 'NETWORK',
          messageKey: 'error.network',
        ),
        queuer: (request) async => throw StateError('store down'),
      );
      final outcome = await c.save();
      expect(outcome, isA<ItemSaveFailure>());
      expect(c.busy, isFalse);
    });

    test('validation failure never calls saver', () async {
      var calls = 0;
      final c = _freshController(
        saver: (request, key) async {
          calls++;
          return itemSheetSavedDefectAssessment();
        },
      );
      final outcome = await c.save();
      expect(outcome, isA<ItemSaveValidationFailed>());
      expect(calls, 0);
      expect(c.busy, isFalse);
    });

    test('text edits arm autosave; measurement edits do too', () {
      final c = _freshController();
      c.setTextValue('LOCATION', null, 'Front left');
      expect(c.autoSaveArmed, isTrue);
      c.autoSaveArmed = false;
      c.setMeasurement(null, 2);
      expect(c.autoSaveArmed, isTrue);
    });

    test('skip enters the persisted state and arms autosave', () {
      final base = _brakesItem();
      final nonSafety = ChecklistItem.fromJson({
        ...base.toJson(),
        'safetyCritical': false,
      });
      final c = _freshController(item: nonSafety);
      expect(c.skip(), isTrue);
      expect(c.skipState, ItemSkipState.skippedTemp);
      expect(c.selectedResultCode, 'NOT_CHECKED');
      expect(c.autoSaveArmed, isTrue);
    });
  });

  group('TCH-01 score tolerance and override reason', () {
    ItemAssessmentController ready() {
      final c = _freshController()..selectResult('DEFECT_FOUND');
      _satisfyEvidenceAndMeasurement(c);
      c.setOptionValue('SEVERITY', null, 'MAJOR');
      return c;
    }

    test('exact resolved score is accepted without a reason', () {
      final c = ready();
      // The band default (30) is exactly what the server resolves: no override.
      expect(c.score, 30);
      expect(c.scoreIsOverride, isFalse);
      expect(c.scoreOverrideReasonMissing, isFalse);
      expect(c.canSave, isTrue);
      expect(c.buildRequest().score, 30);
      expect(c.buildRequest().scoreOverrideReason, isNull);
    });

    test('override within the band blocks save until a reason is entered', () {
      final c = ready()..setScore(45);
      expect(c.scoreIsOverride, isTrue);
      expect(c.scoreValid, isTrue);
      expect(c.canSave, isFalse);
      expect(
        c.validationIssues.map((i) => i.kind),
        contains(ItemValidationKind.scoreOverrideReasonRequired),
      );

      // Blank text is not a reason.
      c.setScoreOverrideReason('   ');
      expect(c.canSave, isFalse);

      c.setScoreOverrideReason('Pads still serviceable');
      expect(c.canSave, isTrue);
      final request = c.buildRequest();
      expect(request.score, 45);
      expect(request.scoreOverrideReason, 'Pads still serviceable');
    });

    test('editing back to the resolved score drops the stale reason', () {
      final c = ready()
        ..setScore(45)
        ..setScoreOverrideReason('Pads still serviceable');
      c.setScore(30);
      expect(c.scoreIsOverride, isFalse);
      final request = c.buildRequest();
      expect(request.score, 30);
      expect(request.scoreOverrideReason, isNull);
    });

    test('a saved override reason is re-seeded with the assessment', () {
      final saved = itemSheetSavedDefectAssessment(
        scoreOverrideReason: 'Pads still serviceable',
      );
      final c = _freshController(item: _brakesItem(assessment: saved));
      expect(c.scoreOverrideReason, 'Pads still serviceable');
    });
  });
}
