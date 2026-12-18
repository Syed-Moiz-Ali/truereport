/// Baseline defect characterisation (T0-01): pins the CURRENT behaviour of
/// the three T1 defects so T-01/T-02/T-03 have a green-to-green contract.
/// These tests assert the buggy behaviour on purpose - when a fix lands the
/// matching test is updated in that card, never silently deleted.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/features/inspection/item_assessment_controller.dart';
import 'package:technician_app/src/features/inspection/item_assessment_logic.dart';
import 'package:technician_app/src/features/inspection/item_payload.dart';
import 'package:technician_app/src/features/inspection/item_skip_actions.dart';
import 'package:technician_app/src/features/inspection/item_skip_state.dart';
import 'package:technician_app/src/inspection_models.dart';

import 'support/item_sheet_fixture.dart';

ChecklistItem _brakesItem() => itemSheetChecklist().items.firstWhere(
  (item) => item.labelEn == 'Brake lines and hoses',
);

/// Copy of the shared fixture with served-JSON overrides (the same shape the
/// API sends), so each defect is isolated without repeating a 40-field
/// constructor.
ChecklistItem _brakesWith(Map<String, Object?> overrides) =>
    ChecklistItem.fromJson({..._brakesItem().toJson(), ...overrides});

ItemAssessmentController _controller(
  ChecklistItem item, {
  AssessmentSaver? saver,
}) => seedItemAssessmentController(
  item: item,
  readOnly: false,
  saver: saver,
  nowMillis: () => 1234567890,
  idempotencyKeyFactory: () => 't0-01-key',
);

void main() {
  group('skip loss', () {
    // T0-01 pinned: skip() only flipped an in-memory flag and the host
    // navigated away with no payload, so a reload lost it and the item
    // stayed unfinished.
    // T-01 FIXED: skip() enters SKIPPED_TEMP, arms auto-save and rides the
    // ordinary assessment payload as the canonical NOT_CHECKED result, so
    // the state survives reload/exit/sync. Safety-critical items are
    // refused (config gate).
    test('skip is persisted: armed, saved and rebuilt after reload', () async {
      AssessmentRequest? sent;
      var saves = 0;
      final item = _brakesWith({'safetyCritical': false});
      final c = _controller(
        item,
        saver: (request, key) async {
          saves++;
          sent = request;
          return itemSheetSavedDefectAssessment(
            resultCode: 'NOT_CHECKED',
            severityCode: '',
            issueValues: const [],
          );
        },
      )..skip();

      expect(c.skipState, ItemSkipState.skippedTemp);
      expect(c.selectedResultCode, 'NOT_CHECKED');
      expect(c.autoSaveArmed, isTrue, reason: 'skip arms the payload path');
      expect(c.blocksCompletion, isTrue, reason: 'skipped is not done');
      expect(saves, 0, reason: 'armed first, saved by the host/auto-save');

      expect(await c.save(), isA<ItemSaveSuccess>());
      expect(saves, 1);
      expect(sent!.resultCode, 'NOT_CHECKED');

      // Reload (the sheet re-seeds from the served/offline item) keeps it.
      final reloaded = _controller(
        _brakesWith({
          'safetyCritical': false,
          'assessment': itemSheetSavedDefectAssessment(
            resultCode: 'NOT_CHECKED',
            severityCode: '',
            issueValues: const [],
          ).toJson(),
        }),
      );
      expect(reloaded.skipState, ItemSkipState.skippedTemp);
      expect(reloaded.selectedResultCode, 'NOT_CHECKED');
    });

    test('safety-critical items cannot skip', () {
      final c = _controller(_brakesItem())..skip();
      expect(c.skipState, ItemSkipState.none);
      expect(c.selectedResultCode, isNull);
      expect(c.autoSaveArmed, isFalse);
    });

    test('unable needs a reason; N/A is final and does not block', () {
      final unable = _controller(_brakesWith({'safetyCritical': false}))
        ..markUnableToInspect('');
      expect(unable.skipState, ItemSkipState.unableToInspect);
      expect(unable.blocksCompletion, isTrue);
      expect(unable.reasonMissing, isTrue);
      expect(unable.canSave, isFalse);
      unable.setSkipReason('Caliper bolt seized');
      expect(unable.canSave, isTrue, reason: 'no readings/evidence needed');
      final request = unable.buildRequest();
      expect(request.resultCode, 'COULD_NOT_VERIFY');
      expect(request.reasonCode, 'Caliper bolt seized');

      final na = _controller(_brakesWith({'safetyCritical': false}))
        ..markNotApplicable();
      expect(na.skipState, ItemSkipState.notApplicable);
      expect(na.blocksCompletion, isFalse);
      expect(na.canSave, isTrue);
    });
  });

  group('autosave hole', () {
    // DEFECT T0-01: NUMBER/TEXT edits deliberately did not arm auto-save
    // (item_assessment_controller.dart, legacy parity) while the sheet
    // auto-saved only when autoSaveArmed, so leaving the screen lost the
    // input.
    // T-02 FIXED: TEXT and valid NUMBER writes arm auto-save like options
    // and measurements; an unparseable NUMBER never does because the
    // payload builder would silently drop it.
    IssueField odometer() => const IssueField(
      fieldCode: 'ODOMETER',
      labelEn: 'Odometer',
      labelAr: 'العداد',
      inputType: 'NUMBER',
      optionSetCode: null,
      allowedOptionCodes: [],
      required: false,
      requiredForStatuses: [],
      minValue: null,
      maxValue: null,
      decimalPlaces: null,
      unitSetCode: null,
      dependsOnFieldCode: null,
      dependsOnValueCode: null,
      allowMultiple: false,
      allowFreeText: false,
      sortOrder: 3,
      options: [],
    );

    ChecklistItem brakesWithOdometer() {
      final base = _brakesItem();
      return ChecklistItem.fromJson({
        ...base.toJson(),
        'issueFields': [
          ...base.issueFields.map((field) => field.toJson()),
          odometer().toJson(),
        ],
      });
    }

    test(
      'text and valid number writes arm autosave; invalid numbers do not',
      () {
        final c = _controller(brakesWithOdometer());

        // TEXT and NUMBER share this write path (item_form_services.dart).
        c.setTextValue('LOCATION', null, 'Front left wheel well');
        expect(c.autoSaveArmed, isTrue, reason: 'T-02: TEXT is autosaved');

        c.autoSaveArmed = false;
        c.setTextValue('ODOMETER', null, '12345');
        expect(c.autoSaveArmed, isTrue, reason: 'a valid NUMBER is autosaved');

        c.autoSaveArmed = false;
        c.setTextValue('ODOMETER', null, '12abc');
        expect(
          c.autoSaveArmed,
          isFalse,
          reason: 'an unparseable NUMBER is never persisted',
        );

        c.setOptionValue('SEVERITY', null, 'MAJOR');
        expect(c.autoSaveArmed, isTrue, reason: 'option edits are autosaved');

        c.autoSaveArmed = false;
        c.setMeasurement(null, 2);
        expect(c.autoSaveArmed, isTrue, reason: 'measurements are autosaved');
      },
    );
  });

  group('score mismatch', () {
    // Server resolution mirrored from TechnicianInspectionService:
    // a null score on a banded result gets the band default (the
    // `if (scoreBand != null)` block) and a null score on an unbanded result
    // gets defaultScore() 100/70/40 for PASS/ATTENTION/DEFECT. T-03 landed:
    // the client mirrors this exact order (item_score.dart) and the server
    // stays authoritative.
    const serverPassDefault = 100;
    const serverDefectBandDefault = 30;

    // T-03 FIXED: PASS has no score band, so the client used to send score
    // null while the server filled its approved default (100). The client
    // now submits the same resolved default.
    test('T-03: PASS without a score band submits the server default 100', () {
      final item = _brakesWith({
        'scoreBands': const <Object>[],
        'measurementBands': const <Object>[],
        'evidenceRules': [
          const EvidenceRule(
            resultCode: 'NO_ISSUE_OBSERVED',
            minPhotos: 0,
            minVideos: 0,
            minNotesChars: 0,
            requiredEvidenceType: null,
          ).toJson(),
        ],
      });
      final c = _controller(item)..selectResult('NO_ISSUE_OBSERVED');
      expect(c.canSave, isTrue);
      final client = c.buildRequest().score;
      expect(
        (client: client, server: serverPassDefault),
        (client: 100, server: 100),
      );
    });

    // T-03 FIXED: clearing the score field used to leave a saveable null
    // that the server silently replaced with the result band default. A
    // banded result now blocks save until the field carries a value.
    test('T-03: cleared score on DEFECT blocks save instead of a silent '
        'band default', () {
      final item = _brakesWith({
        'evidenceRules': [
          const EvidenceRule(
            resultCode: 'DEFECT_FOUND',
            minPhotos: 0,
            minVideos: 0,
            minNotesChars: 0,
            requiredEvidenceType: null,
          ).toJson(),
        ],
      });
      final c = _controller(item)..selectResult('DEFECT_FOUND');
      c.setMeasurement(null, 2);
      c.setOptionValue('SEVERITY', null, 'MAJOR');
      c.setScore(null); // the score field was cleared
      expect(c.canSave, isFalse);
      expect(
        c.validationIssues.map((issue) => issue.kind),
        contains(ItemValidationKind.scoreRequired),
      );

      // Re-entering the band default saves exactly the value the server
      // would have resolved on its own.
      c.setScore(serverDefectBandDefault);
      expect(c.canSave, isTrue);
      expect(c.buildRequest().score, serverDefectBandDefault);
    });
  });
}
