/// FIX.4/IMP-25: field-level conflict diff — labelled rows for result,
/// severity, score, per-index measurements with unit + band verdict,
/// per-value issue fields, notes per language and reason; unknown fields
/// humanized (never camelCase/raw codes); only differing fields
/// highlighted, with the header changed-count.
library;

import 'dart:convert';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/sync/conflict_diff.dart';
import 'package:technician_app/src/features/sync/sync_diff.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

const Map<String, String> _messages = <String, String>{
  'result': 'Result',
  'severity': 'Severity',
  'technicianScore': 'Score',
  'technicianNotes': 'Notes',
  'noIssueObserved': 'No issue observed',
  'defectFound': 'Defect found',
  'attentionRecommended': 'Attention recommended',
  'notApplicable': 'Not applicable',
  'notChecked': 'Not checked',
  'minor': 'Minor',
  'moderate': 'Moderate',
  'major': 'Major',
  'safetyCritical': 'Safety critical',
};

UiStrings get _t => UiStrings.fromMessages(_messages);

List<ConflictFieldDiff> _diff(
  Map<String, dynamic> server,
  Map<String, dynamic> client, {
  ChecklistItem? item,
}) => buildConflictDiff(
  t: _t,
  language: 'en',
  clientJson: jsonEncode(client),
  serverJson: jsonEncode(server),
  item: item,
);

ConflictFieldDiff _row(List<ConflictFieldDiff> rows, String label) =>
    rows.singleWhere((r) => r.label == label);

ChecklistItem _bandedItem() => const ChecklistItem(
  itemCode: 'brake_pads_front',
  itemVersionId: 'iv-brake_pads_front-3',
  categoryCode: 'brakes',
  sortOrder: 1,
  labelEn: 'Front brake pads',
  labelAr: 'تيل الفرامل الأمامية',
  instructionEn: 'Inspect pads',
  instructionAr: 'افحص التيل',
  standardSpecEn: 'Min 3 mm',
  standardSpecAr: 'الحد الأدنى 3 مم',
  measurementUnit: 'mm',
  sensorTool: 'caliper',
  safetyCritical: true,
  multiPoint: true,
  multiPointIndexes: const <String>['LEFT', 'RIGHT'],
  allowFreeTextNote: false,
  noteRequirement: 'required',
  resultOptions: const <String>[
    'NO_ISSUE_OBSERVED',
    'ATTENTION_RECOMMENDED',
    'DEFECT_FOUND',
  ],
  scoreBands: const <ScoreBand>[],
  evidenceRules: const <EvidenceRule>[],
  issueFields: const <IssueField>[],
  measurementBands: const <MeasurementBand>[
    MeasurementBand(
      fieldCode: 'MEASUREMENT',
      unitCode: 'mm',
      direction: null,
      minValue: 4,
      maxValue: null,
      resultCode: 'NO_ISSUE_OBSERVED',
      defaultScore: 90,
      labelEn: 'Serviceable',
      labelAr: '',
    ),
    MeasurementBand(
      fieldCode: 'MEASUREMENT',
      unitCode: 'mm',
      direction: null,
      minValue: 0,
      maxValue: 4,
      resultCode: 'DEFECT_FOUND',
      defaultScore: 20,
      labelEn: 'Severely worn',
      labelAr: '',
    ),
  ],
  assessment: null,
);

void main() {
  test('three differing fields flagged; unchanged measurement not', () {
    final rows = _diff(
      <String, dynamic>{
        'resultCode': 'NO_ISSUE_OBSERVED',
        'severityCode': null,
        'score': 95,
        'notesEn': 'Same note',
        'measurements': <dynamic>[
          <String, dynamic>{
            'fieldCode': 'MEASUREMENT',
            'valueIndex': '',
            'numericValue': 5,
            'unitCode': 'mm',
          },
        ],
      },
      <String, dynamic>{
        'resultCode': 'DEFECT_FOUND',
        'severityCode': 'MAJOR',
        'score': 40,
        'notesEn': 'Same note',
        'measurements': <dynamic>[
          <String, dynamic>{
            'fieldCode': 'MEASUREMENT',
            'valueIndex': '',
            'numericValue': 5,
            'unitCode': 'mm',
          },
        ],
      },
    );

    final result = _row(rows, 'Result');
    expect(result.changed, isTrue);
    expect(result.serverValue, 'No issue observed');
    expect(result.yoursValue, 'Defect found');

    final severity = _row(rows, 'Severity');
    expect(severity.changed, isTrue);
    expect(severity.yoursValue, 'Major');

    final score = _row(rows, 'Score');
    expect(score.changed, isTrue);
    expect(score.serverValue, '95');
    expect(score.yoursValue, '40');

    final measurement = rows.singleWhere(
      (r) => r.label.startsWith('Measurement'),
    );
    expect(
      measurement.changed,
      isFalse,
      reason: 'identical values stay unhighlighted',
    );
    expect(measurement.serverValue, measurement.yoursValue);

    expect(rows.where((r) => r.changed).map((r) => r.label), <String>[
      'Result',
      'Severity',
      'Score',
    ]);
  });

  test('measurements carry unit + band verdict per index', () {
    final rows = _diff(
      <String, dynamic>{
        'measurements': <dynamic>[
          <String, dynamic>{
            'fieldCode': 'MEASUREMENT',
            'valueIndex': 'LEFT',
            'numericValue': 5,
            'unitCode': 'mm',
          },
          <String, dynamic>{
            'fieldCode': 'MEASUREMENT',
            'valueIndex': 'RIGHT',
            'numericValue': 6,
            'unitCode': 'mm',
          },
        ],
      },
      <String, dynamic>{
        'measurements': <dynamic>[
          <String, dynamic>{
            'fieldCode': 'MEASUREMENT',
            'valueIndex': 'LEFT',
            'numericValue': 2,
            'unitCode': 'mm',
          },
          <String, dynamic>{
            'fieldCode': 'MEASUREMENT',
            'valueIndex': 'RIGHT',
            'numericValue': 6,
            'unitCode': 'mm',
          },
        ],
      },
      item: _bandedItem(),
    );

    final left = _row(rows, 'Measurement · LEFT');
    expect(left.serverValue, '5 mm · Serviceable');
    expect(left.yoursValue, '2 mm · Severely worn');
    expect(left.changed, isTrue);

    final right = _row(rows, 'Measurement · RIGHT');
    expect(right.serverValue, '6 mm · Serviceable');
    expect(right.yoursValue, '6 mm · Serviceable');
    expect(right.changed, isFalse);
  });

  test('notes diff per language, not collapsed to one', () {
    final rows = _diff(
      <String, dynamic>{
        'notesEn': 'Workshop replaced the pads',
        'notesAr': 'استبدلت الورشة التيل',
      },
      <String, dynamic>{
        'notesEn': 'Worn pads',
        'notesAr': 'استبدلت الورشة التيل',
      },
    );

    final en = _row(rows, 'Notes · EN');
    expect(en.changed, isTrue);
    expect(en.serverValue, 'Workshop replaced the pads');
    expect(en.yoursValue, 'Worn pads');

    final ar = _row(rows, 'Notes · AR');
    expect(ar.changed, isFalse);
    expect(ar.serverValue, ar.yoursValue);
  });

  test('unknown fields are humanized, values are words not codes', () {
    final rows = _diff(
      <String, dynamic>{'torqueSpecNm': 'TORQUE_OK', 'resultCode': 'PASS'},
      <String, dynamic>{
        'torqueSpecNm': 'CHECK_TORQUE_SOON',
        'resultCode': 'PASS',
      },
    );

    final unknown = _row(rows, 'Torque spec nm');
    expect(unknown.serverValue, 'Torque ok');
    expect(unknown.yoursValue, 'Check torque soon');
    expect(unknown.changed, isTrue);

    for (final row in rows) {
      expect(row.label, isNot(contains('torqueSpecNm')));
      expect(row.label, isNot(contains('_')));
      expect(row.serverValue, isNot(contains('CHECK_TORQUE_SOON')));
      expect(row.yoursValue, isNot(contains('TORQUE_OK')));
    }
  });

  testWidgets('card header counts changed; only changed rows highlighted', (
    tester,
  ) async {
    const fields = <ConflictFieldDiff>[
      ConflictFieldDiff(
        label: 'Result',
        serverValue: 'No issue observed',
        yoursValue: 'Defect found',
        changed: true,
      ),
      ConflictFieldDiff(
        label: 'Severity',
        serverValue: '—',
        yoursValue: 'Major',
        changed: true,
      ),
      ConflictFieldDiff(
        label: 'Score',
        serverValue: '95',
        yoursValue: '40',
        changed: true,
        ltr: true,
      ),
      ConflictFieldDiff(
        label: 'Measurement',
        serverValue: '5 mm',
        yoursValue: '5 mm',
        changed: false,
        ltr: true,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: ConflictDiffCard(
              fields: fields,
              serverTitle: 'Server',
              yoursTitle: 'Your version',
              changedLabel: '3 changed',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 changed'), findsOneWidget);
    expect(
      find.byKey(const Key('conflict-diff-changed-count')),
      findsOneWidget,
    );

    Color colorOf(String key) =>
        tester.widget<Container>(find.byKey(ValueKey<String>(key))).color ??
        TorquePalette.transparent;
    expect(colorOf('conflict-field-0'), TorquePalette.warningSoft);
    expect(colorOf('conflict-field-1'), TorquePalette.warningSoft);
    expect(colorOf('conflict-field-2'), TorquePalette.warningSoft);
    expect(colorOf('conflict-field-3'), TorquePalette.transparent);
  });
}
