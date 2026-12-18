/// C5-01 compatibility regression pack (categories-items redesign §26):
/// the offline snapshot is the compatibility boundary - a cached checklist
/// keeps its codes and localized labels through the JSON / Drift round-trip,
/// and the cache stays tenant-scoped.
///
/// Matrix - step -> test:
///
/// | §26 step | Where |
/// |---|---|
/// | Snapshot carries fields, options, bands, evidence rules, guide refs | NEW `the served snapshot round-trips...` |
/// | Localized labels frozen in the snapshot survive later master edits | NEW same test (client copy is verbatim) + server `CompatibilityRegressionTest.pinnedChecklistFreezesLabelsAndCodesAgainstLaterMasterEdits` |
/// | Language switches never renumber codes | NEW same test + server `CompatibilityRegressionTest` (ar re-read) |
/// | Offline create/assess/evidence -> reconnect -> sync | COVERED BY `offline_job_replay_test.dart` ('reconnect drains the create first...', 'dependents are held...') |
/// | Conflict preserved and resolved | COVERED BY `../sync/sync_service_drain_test.dart` ('forced conflict...'), `../sync/conflict_preservation_test.dart` |
/// | Rejected-but-retained replay | COVERED BY `offline_job_replay_test.dart` ('suspended-org replay is rejected-but-retained...') |
/// | Storage quota / eviction | COVERED BY `storage_lifecycle_test.dart` ('quota and eviction' group) |
/// | Branch switch no wipe vs account change wipe | COVERED BY `offline_scope_test.dart` ('branch switch only rebinds...', 'account change wipes account data and keeps the queue') |
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_scope.dart';
import 'package:technician_app/src/offline/offline_store.dart';

import '../support/fixtures.dart' as fixtures;

const OfflineScope _scopeA = OfflineScope(
  organisationId: 'org-1',
  workshopId: 'ws-1',
  userId: 'tech-1',
);

const OfflineScope _otherBranch = OfflineScope(
  organisationId: 'org-1',
  workshopId: 'ws-9',
  userId: 'tech-1',
);

const String _jobId = 'job-c5-01';

/// One checklist item exactly as the server serves it: result options,
/// score bands, evidence rules, issue fields with options, measurement
/// bands, multi-point indexes and the en/ar + resolved labels.
Map<String, dynamic> _itemJson() => <String, dynamic>{
  'itemCode': 'brake_pads_front',
  'itemVersionId': 'iv-brake-pads-front-3',
  'categoryCode': 'brakes',
  'sortOrder': 1,
  'labelEn': 'Front brake pads',
  'labelAr': 'فحمات الفرامل الأمامية',
  'instructionEn': 'Measure the pad thickness',
  'instructionAr': 'قس سمك الفحمات',
  'standardSpecEn': 'Min 3 mm',
  'standardSpecAr': 'الحد الأدنى ٣ مم',
  'measurementUnit': 'mm',
  'sensorTool': 'calibrated-gauge',
  'safetyCritical': true,
  'multiPoint': true,
  'multiPointIndexes': <String>['FL', 'FR'],
  'allowFreeTextNote': false,
  'noteRequirement': 'required',
  'resultOptions': <String>[
    'NO_ISSUE_OBSERVED',
    'ATTENTION_RECOMMENDED',
    'DEFECT_FOUND',
  ],
  'scoreBands': <dynamic>[
    <String, dynamic>{
      'resultCode': 'NO_ISSUE_OBSERVED',
      'minScore': 90,
      'maxScore': 100,
      'defaultScore': 100,
      'criteriaEn': 'Pad within spec',
      'criteriaAr': 'الفحمة ضمن المواصفات',
    },
    <String, dynamic>{
      'resultCode': 'DEFECT_FOUND',
      'minScore': 0,
      'maxScore': 40,
      'defaultScore': 30,
      'criteriaEn': 'Pad below minimum',
      'criteriaAr': 'الفحمة أقل من الحد',
    },
  ],
  'evidenceRules': <dynamic>[
    <String, dynamic>{
      'resultCode': 'DEFECT_FOUND',
      'minPhotos': 1,
      'minVideos': 0,
      'minNotesChars': 10,
      'requiredEvidenceType': 'PHOTO',
    },
  ],
  'issueFields': <dynamic>[
    <String, dynamic>{
      'fieldCode': 'SEVERITY',
      'fieldRole': 'SEVERITY',
      'labelEn': 'Severity',
      'labelAr': 'الشدة',
      'inputType': 'SELECT',
      'optionSetCode': 'SEVERITY',
      'options': <dynamic>[
        <String, dynamic>{
          'code': 'SEVERE',
          'labelEn': 'Severe',
          'labelAr': 'شديد',
          'sortOrder': 0,
          'labelKey': 'severity.severe',
          'label': 'Severo',
        },
      ],
      'allowedOptionCodes': <String>['SEVERE'],
      'required': true,
      'requiredForStatuses': <String>['DEFECT_FOUND'],
      'minValue': null,
      'maxValue': null,
      'decimalPlaces': null,
      'unitSetCode': null,
      'dependsOnFieldCode': null,
      'dependsOnValueCode': null,
      'allowMultiple': false,
      'allowFreeText': false,
      'sortOrder': 0,
    },
    <String, dynamic>{
      'fieldCode': 'MEASUREMENT',
      'fieldRole': 'MEASUREMENT',
      'labelEn': 'Measured thickness',
      'labelAr': 'السمك المقاس',
      'inputType': 'NUMBER',
      'optionSetCode': null,
      'options': <dynamic>[],
      'allowedOptionCodes': <String>[],
      'required': true,
      'requiredForStatuses': <String>[],
      'minValue': 0,
      'maxValue': 30,
      'decimalPlaces': 2,
      'unitSetCode': 'LENGTH',
      'dependsOnFieldCode': null,
      'dependsOnValueCode': null,
      'allowMultiple': false,
      'allowFreeText': false,
      'sortOrder': 1,
    },
  ],
  'measurementBands': <dynamic>[
    <String, dynamic>{
      'fieldCode': 'MEASUREMENT',
      'unitCode': 'mm',
      'direction': 'BELOW',
      'minValue': 0,
      'maxValue': 2.9,
      'resultCode': 'DEFECT_FOUND',
      'defaultScore': 30,
      'labelEn': 'Replace',
      'labelAr': 'استبدال',
    },
  ],
  'assessment': null,
  'label': 'Pastillas de freno',
  'instruction': 'Mide el grosor',
  'standardSpec': 'Mín 3 mm',
};

/// Every identifier the workflow keys on. Labels are deliberately absent -
/// a language switch may change words, never these.
String _codeFingerprint(ChecklistItem item) => <String>[
  item.itemCode,
  item.itemVersionId,
  item.categoryCode,
  item.multiPointIndexes.join(','),
  item.resultOptions.join(','),
  item.scoreBands.map((band) => band.resultCode).join(','),
  item.evidenceRules.map((rule) => rule.resultCode).join(','),
  item.issueFields
      .map(
        (field) =>
            '${field.fieldCode}:${field.options.map((option) => option.code).join('+')}',
      )
      .join(','),
  item.measurementBands
      .map((band) => '${band.fieldCode}:${band.unitCode}:${band.resultCode}')
      .join(','),
].join('|');

/// Labels the technician reads, per language, from the same snapshot.
Map<String, String> _labels(ChecklistItem item) => <String, String>{
  for (final language in <String>['en', 'ar', 'es', 'fr'])
    language:
        '${item.labelFor(language)}|${item.instructionFor(language)}|'
        '${item.standardSpecFor(language)}',
};

Checklist _checklist(ChecklistItem item) =>
    Checklist.fromJson(<String, dynamic>{
      'job': fixtures.jobSummary(id: _jobId).toJson(),
      'pinned': <String, dynamic>{
        'templateVersionId': 'tplv-c5',
        'templateVersionNo': 1,
        'snapshotHash': 'sha256:c5',
      },
      'categories': <dynamic>[],
      'items': <dynamic>[item.toJson()],
      'progress': <String, dynamic>{'completed': 0, 'total': 1},
      'serverRevision': 3,
    });

void main() {
  test('the served snapshot round-trips without losing a code or a label', () {
    final served = ChecklistItem.fromJson(_itemJson());

    // The snapshot really carries every config list the card names.
    expect(served.resultOptions, isNotEmpty);
    expect(served.scoreBands, isNotEmpty);
    expect(served.evidenceRules, isNotEmpty);
    expect(served.issueFields, isNotEmpty);
    expect(served.measurementBands, isNotEmpty);
    expect(served.multiPointIndexes, <String>['FL', 'FR']);

    // Offline replay writes toJson() and reads fromJson() again: the codes
    // and the frozen labels must survive byte-for-byte semantics.
    final replayed = ChecklistItem.fromJson(served.toJson());

    expect(_codeFingerprint(replayed), _codeFingerprint(served));
    expect(_labels(replayed), _labels(served));

    // Language switching only ever changes words: en/ar are frozen in the
    // snapshot, es/fr use the resolved label, and the codes above are the
    // same under every language.
    expect(served.labelFor('en'), 'Front brake pads');
    expect(served.labelFor('ar'), 'فحمات الفرامل الأمامية');
    expect(served.labelFor('es'), 'Pastillas de freno');
    expect(served.labelFor('fr'), 'Pastillas de freno');
    final severity = served.issueFields.firstWhere(
      (field) => field.fieldCode == 'SEVERITY',
    );
    expect(severity.labelFor('ar'), 'الشدة');
    expect(severity.options.single.labelFor('ar'), 'شديد');
    expect(
      severity.options.single.code,
      'SEVERE',
      reason: 'the option code is identity, the label is presentation',
    );
  });

  test(
    'the Drift cache serves the snapshot verbatim and stays scoped',
    () async {
      final store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
      addTearDown(store.close);
      final served = ChecklistItem.fromJson(_itemJson());

      await store.bindScope(_scopeA);
      await store.saveCleanChecklist(_checklist(served));

      final cached = (await store.loadCleanChecklist(_jobId))!.items.single;
      expect(_codeFingerprint(cached), _codeFingerprint(served));
      expect(_labels(cached), _labels(served));

      // Another branch reads nothing, and the original branch sees the same
      // snapshot again - a branch switch rebinds, it never rewrites the cache.
      await store.bindScope(_otherBranch);
      expect(await store.loadCleanChecklist(_jobId), isNull);
      await store.bindScope(_scopeA);
      final rebound = (await store.loadCleanChecklist(_jobId))!.items.single;
      expect(_codeFingerprint(rebound), _codeFingerprint(served));
      expect(_labels(rebound), _labels(served));
    },
  );
}
