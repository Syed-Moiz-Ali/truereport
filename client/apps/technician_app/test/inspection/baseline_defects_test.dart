/// Baseline defect characterisation (T0-01): pins the CURRENT behaviour of
/// the three T1 defects so T-01/T-02/T-03 have a green-to-green contract.
/// These tests assert the buggy behaviour on purpose - when a fix lands the
/// matching test is updated in that card, never silently deleted.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/features/inspection/item_assessment_controller.dart';
import 'package:technician_app/src/features/inspection/item_assessment_logic.dart';
import 'package:technician_app/src/features/inspection/item_payload.dart';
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
    // DEFECT T0-01: skip() only flips an in-memory flag
    // (item_assessment_controller.dart:365-366) and the host navigates away
    // with no payload (item_sheet_form.dart:273-276), so the item stays
    // unfinished and the state is lost on reload. Fixed in T-01.
    test('skip is memory-only: nothing is armed, persisted or rebuilt', () {
      var saves = 0;
      final c = _controller(
        _brakesItem(),
        saver: (request, key) async {
          saves++;
          return itemSheetSavedDefectAssessment();
        },
      )..skip();

      expect(c.skipped, isTrue);
      expect(c.autoSaveArmed, isFalse);
      expect(saves, 0);

      // No result was recorded, so no request can even be built.
      expect(c.selectedResultCode, isNull);
      expect(c.buildRequest, throwsA(anything));

      // Reload (the sheet re-seeds from the served item) loses the flag.
      final reloaded = _controller(c.item);
      expect(reloaded.skipped, isFalse);
      expect(reloaded.selectedResultCode, isNull);
      expect(reloaded.item.assessment, isNull);
    });
  });

  group('autosave hole', () {
    // DEFECT T0-01: NUMBER/TEXT edits deliberately do not arm auto-save
    // (item_assessment_controller.dart:216-219, legacy parity) while the
    // sheet auto-saves only when autoSaveArmed (item_sheet_form.dart:307-311),
    // so leaving the screen loses the input. Fixed in T-02.
    test(
      'text/number writes never arm autosave; options and measurements do',
      () {
        final c = _controller(_brakesItem());

        // TEXT and NUMBER fields share this write path
        // (item_form_services.dart:32-34).
        c.setTextValue('LOCATION', null, 'Front left wheel well');
        expect(c.autoSaveArmed, isFalse, reason: 'TEXT edit is not autosaved');

        c.setTextValue('ODOMETER', null, '12345');
        expect(
          c.autoSaveArmed,
          isFalse,
          reason: 'NUMBER edit is not autosaved',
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
    // gets defaultScore() 100/70/40 for PASS/ATTENTION/DEFECT. Re-read both
    // blocks when T-03 lands.
    const serverPassDefault = 100;
    const serverDefectBandDefault = 30;

    // DEFECT T0-01: PASS has no score band, so the client sends score null;
    // the server fills its approved default (100) and the stored assessment
    // is not what the technician saw. Fixed in T-03.
    test('PASS without a score band: client null vs server 100', () {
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
        (client: null, server: 100),
      );
    });

    // DEFECT T0-01: clearing the score field leaves the client score null
    // and still saveable (scoreValid ignores a null value) while the server
    // re-applies the result band default. Fixed in T-03.
    test('cleared score on DEFECT: client null vs server band default 30', () {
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
      expect(c.canSave, isTrue);
      final client = c.buildRequest().score;
      expect(
        (client: client, server: serverDefectBandDefault),
        (client: null, server: 30),
      );
    });
  });
}
