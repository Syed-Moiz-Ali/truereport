/// T-06 / C4-01: field-role metadata replaces magic codes on the technician
/// client. Proves role-only fields execute (severity auto-select, issue
/// section rendering, finding-note ordering), old snapshots fall back to the
/// legacy code mapping, and unknown roles stay custom content.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/finding_note.dart';
import 'package:technician_app/src/features/inspection/item_assessment_controller.dart';
import 'package:technician_app/src/features/inspection/item_assessment_logic.dart';
import 'package:technician_app/src/features/inspection/item_issue_section.dart';
import 'package:technician_app/src/features/inspection/item_payload.dart';
import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/item_sheet_fixture.dart';

ChecklistItem _brakesItem() => itemSheetChecklist().items.firstWhere(
  (item) => item.labelEn == 'Brake lines and hoses',
);

/// The fixture item with its issue fields replaced.
ChecklistItem _withFields(List<Map<String, dynamic>> fields) =>
    ChecklistItem.fromJson({..._brakesItem().toJson(), 'issueFields': fields});

Map<String, dynamic> _severityField({
  String code = 'BRAKE_SEV',
  String? role = 'SEVERITY',
  List<String> options = const ['MINOR', 'MAJOR', 'SAFETY_CRITICAL'],
}) => {
  'fieldCode': code,
  'fieldRole': ?role,
  'labelEn': 'Severity',
  'labelAr': 'الشدة',
  'inputType': 'SELECT',
  'options': [
    for (final option in options) {'code': option, 'labelEn': option},
  ],
  'requiredForStatuses': ['DEFECT_FOUND'],
};

ItemAssessmentController _controller(ChecklistItem item) =>
    seedItemAssessmentController(
      item: item,
      readOnly: false,
      nowMillis: () => 1234567890,
      idempotencyKeyFactory: () => 'test-key',
    );

FindingNoteValue _value(
  String fieldCode, {
  String? fieldRole,
  String? label,
  String? optionLabel,
  String? textValue,
  num? numericValue,
  int sortOrder = 0,
}) => FindingNoteValue(
  fieldCode: fieldCode,
  fieldRole: fieldRole,
  label: label,
  optionLabel: optionLabel,
  textValue: textValue,
  numericValue: numericValue,
  sortOrder: sortOrder,
);

void main() {
  group('FieldRole', () {
    test('parses served role names tolerantly', () {
      for (final role in FieldRole.values) {
        expect(FieldRole.parse(role.wireName), role);
        expect(FieldRole.parse(' ${role.wireName.toLowerCase()} '), role);
      }
      expect(FieldRole.parse(null), isNull);
      expect(FieldRole.parse('  '), isNull);
      expect(FieldRole.parse('NOT_A_ROLE'), isNull);
    });

    test('legacy code mapping mirrors the server 1:1 transition', () {
      final mapping = FieldRole.legacyCodeMapping;
      expect(mapping, hasLength(11));
      expect(mapping['ACTION'], FieldRole.corrective);
      expect(mapping['MEASUREMENT'], FieldRole.measurement);
      expect(mapping['DTC_COUNT'], FieldRole.dtcCount);
      expect(mapping['DTC_CODE'], FieldRole.dtcCode);
      expect(mapping.values.toSet(), FieldRole.values.toSet());
      expect(FieldRole.legacyFromCode('action'), FieldRole.corrective);
      expect(FieldRole.legacyFromCode('CUSTOM_FIELD'), isNull);
      expect(FieldRole.legacyFromCode(null), isNull);
    });

    test('resolve prefers metadata, falls back to the code, else null', () {
      expect(FieldRole.resolve('LOCATION', 'SEVERITY'), FieldRole.location);
      expect(FieldRole.resolve(null, 'SEVERITY'), FieldRole.severity);
      expect(FieldRole.resolve('NOT_A_ROLE', 'ACTION'), FieldRole.corrective);
      expect(FieldRole.resolve('NOT_A_ROLE', 'CUSTOM'), isNull);
      expect(FieldRole.resolve(null, null), isNull);
    });
  });

  group('IssueField metadata', () {
    test('fromJson reads fieldRole and toJson round-trips it', () {
      final field = IssueField.fromJson({
        'fieldCode': 'BRAKE_SEV',
        'fieldRole': 'SEVERITY',
        'labelEn': 'Severity',
      });
      expect(field.role, FieldRole.severity);
      expect(field.toJson()['fieldRole'], 'SEVERITY');
      expect(IssueField.fromJson(field.toJson()).role, FieldRole.severity);
    });

    test('old snapshot without fieldRole falls back to the legacy code', () {
      final legacy = IssueField.fromJson({'fieldCode': 'LOCATION'});
      expect(legacy.fieldRole, isNull);
      expect(legacy.role, FieldRole.location);
    });

    test('unknown role string stays custom content, never an error', () {
      final unknown = IssueField.fromJson({
        'fieldCode': 'FLUID',
        'fieldRole': 'NOT_A_ROLE',
      });
      expect(unknown.role, isNull);
    });

    test('fieldByRole finds role-only and legacy fields', () {
      final roleOnly = _withFields([
        _severityField(),
        {'fieldCode': 'LOCATION', 'labelEn': 'Location', 'inputType': 'TEXT'},
      ]);
      expect(roleOnly.fieldByRole(FieldRole.severity)?.fieldCode, 'BRAKE_SEV');
      expect(roleOnly.fieldByRole(FieldRole.location)?.fieldCode, 'LOCATION');
      expect(roleOnly.fieldByRole(FieldRole.dtcCode), isNull);
    });

    test('offline snapshot keeps fieldRole and replays old cache by code', () {
      final served = _withFields([_severityField(code: 'SEVERITY')]);
      final restored = ChecklistItem.fromJson(served.toJson());
      expect(restored.fieldByRole(FieldRole.severity)?.fieldCode, 'SEVERITY');

      final oldCache = served.toJson();
      for (final field in oldCache['issueFields'] as List<dynamic>) {
        (field as Map<String, dynamic>).remove('fieldRole');
      }
      final replayed = ChecklistItem.fromJson(oldCache);
      expect(replayed.fieldByRole(FieldRole.severity)?.fieldCode, 'SEVERITY');
    });

    test('explicit role wins over a conflicting legacy code', () {
      final item = _withFields([
        _severityField(code: 'SEVERITY', role: 'LOCATION'),
      ]);
      expect(item.fieldByRole(FieldRole.location)?.fieldCode, 'SEVERITY');
      expect(item.fieldByRole(FieldRole.severity), isNull);
    });
  });

  group('execution with role-only fields', () {
    test('severity auto-select uses the role field and its real code', () {
      final item = _withFields([
        _severityField(options: const ['MAJOR']),
      ]);
      final c = _controller(item)..selectResult('DEFECT_FOUND');
      expect(c.severityCode, 'MAJOR');
      expect(c.optionValues['BRAKE_SEV']?[null], 'MAJOR');
      expect(c.optionValues.containsKey('SEVERITY'), isFalse);
      final request = c.buildRequest();
      expect(request.severityCode, 'MAJOR');
      expect(
        request.issueValues.single.fieldCode,
        'BRAKE_SEV',
        reason: 'payload keeps the real served code, not the role name',
      );
    });

    test('measurement role is skipped by issue validation', () {
      final item = _withFields([
        {
          'fieldCode': 'PAD_MM',
          'fieldRole': 'MEASUREMENT',
          'labelEn': 'Pad thickness',
          'inputType': 'NUMBER',
          'required': true,
        },
        {
          'fieldCode': 'COLOR',
          'labelEn': 'Colour',
          'inputType': 'TEXT',
          'allowFreeText': true,
          'required': true,
        },
      ]);
      final c = _controller(item)..selectResult('DEFECT_FOUND');
      final requiredIssues = c.validationIssues
          .where((issue) => issue.kind == ItemValidationKind.issueFieldRequired)
          .map((issue) => issue.fieldCode);
      expect(requiredIssues, ['COLOR']);
    });

    test('unknown role field executes as custom content', () {
      final item = _withFields([
        {
          'fieldCode': 'FLUID',
          'fieldRole': 'NOT_A_ROLE',
          'labelEn': 'Fluid colour',
          'inputType': 'TEXT',
          'allowFreeText': true,
        },
      ]);
      final c = _controller(item)..selectResult('DEFECT_FOUND');
      c.setTextValue('FLUID', null, 'Dark brown');
      final request = c.buildRequest();
      expect(request.issueValues.single.fieldCode, 'FLUID');
      expect(request.issueValues.single.textValue, 'Dark brown');
      expect(
        c.validationIssues.where((issue) => issue.fieldCode == 'FLUID'),
        isEmpty,
        reason: 'no role means custom content, never a crash or a role error',
      );
    });
  });

  group('finding note ordering', () {
    test('role-only fields order head, fixed tail, custom, DTC', () {
      final line = composeFindingNote(
        language: 'en',
        resultCode: 'DEFECT_FOUND',
        standardLabels: const {
          FieldRole.dtcCount: 'DTC count',
          FieldRole.dtcCode: 'DTC code',
        },
        values: [
          _value(
            'DTC2',
            fieldRole: 'DTC_CODE',
            textValue: 'P0300',
            sortOrder: 4,
          ),
          _value(
            'URG',
            fieldRole: 'URGENCY',
            optionLabel: 'Monitor',
            sortOrder: 7,
          ),
          _value(
            'Z_CUSTOM',
            label: 'Fluid color',
            textValue: 'Dark',
            sortOrder: 8,
          ),
          _value(
            'ISSUE',
            fieldRole: 'ISSUE_TYPE',
            optionLabel: 'Leaking',
            sortOrder: 1,
          ),
          _value(
            'LOC_A',
            fieldRole: 'LOCATION',
            optionLabel: 'Front left',
            sortOrder: 2,
          ),
          _value(
            'LOC_B',
            fieldRole: 'LOCATION',
            optionLabel: 'Front right',
            sortOrder: 2,
          ),
          _value(
            'COMP',
            fieldRole: 'COMPONENT',
            optionLabel: 'Brake pad',
            sortOrder: 3,
          ),
          _value(
            'COND',
            fieldRole: 'CONDITION',
            optionLabel: 'Worn',
            sortOrder: 5,
          ),
          _value(
            'ACT',
            fieldRole: 'CORRECTIVE',
            optionLabel: 'Replace',
            sortOrder: 6,
          ),
          _value('DTC1', fieldRole: 'DTC_COUNT', numericValue: 2, sortOrder: 3),
        ],
      );
      expect(
        line,
        'Front left, Front right \u2014 Brake pad \u2014 Leaking. '
        'Condition: Worn. Action: Replace. Urgency: Monitor. '
        'Fluid color: Dark. DTC count: 2. DTC code: P0300.',
      );
    });

    test('legacy code-only values compose exactly like role values', () {
      List<FindingNoteValue> values({required bool withRoles}) => [
        _value(
          'LOCATION',
          fieldRole: withRoles ? 'LOCATION' : null,
          optionLabel: 'Front left',
          sortOrder: 2,
        ),
        _value(
          'ISSUE_TYPE',
          fieldRole: withRoles ? 'ISSUE_TYPE' : null,
          optionLabel: 'Worn',
          sortOrder: 1,
        ),
        _value(
          'ACTION',
          fieldRole: withRoles ? 'CORRECTIVE' : null,
          optionLabel: 'Replace',
          sortOrder: 6,
        ),
        _value(
          'URGENCY',
          fieldRole: withRoles ? 'URGENCY' : null,
          optionLabel: 'Monitor',
          sortOrder: 7,
        ),
      ];
      const labels = <FieldRole, String>{};
      final legacy = composeFindingNote(
        language: 'en',
        resultCode: 'DEFECT_FOUND',
        values: values(withRoles: false),
        standardLabels: labels,
      );
      final roles = composeFindingNote(
        language: 'en',
        resultCode: 'DEFECT_FOUND',
        values: values(withRoles: true),
        standardLabels: labels,
      );
      expect(legacy, roles);
      expect(
        legacy,
        'Front left \u2014 Worn. Action: Replace. Urgency: Monitor.',
      );
    });

    test('explicit role wins over the code when ordering', () {
      final line = composeFindingNote(
        language: 'en',
        resultCode: 'DEFECT_FOUND',
        values: [
          _value('LOCATION', fieldRole: 'COMPONENT', optionLabel: 'Brake pad'),
          _value('COMPONENT', fieldRole: 'LOCATION', optionLabel: 'Front'),
        ],
      );
      expect(line, 'Front \u2014 Brake pad.');
    });

    test('unknown role string stays a custom segment, no crash', () {
      final line = composeFindingNote(
        language: 'en',
        resultCode: 'DEFECT_FOUND',
        values: [
          _value(
            'FLUID',
            fieldRole: 'NOT_A_ROLE',
            label: 'Fluid colour',
            textValue: 'Dark',
          ),
        ],
      );
      expect(line, 'Fluid colour: Dark.');
    });
  });

  group('issue section rendering', () {
    Widget mount(ItemAssessmentController controller) {
      final controllers = <String, TextEditingController>{};
      return MaterialApp(
        theme: buildTorqueTheme(AppTheme.light),
        home: UiStringsScope(
          strings: UiStrings.fromMessages(const {
            'technicianIssueDetails': 'Issue details',
          }),
          child: Scaffold(
            body: SingleChildScrollView(
              child: ItemIssueSection(
                controller: controller,
                language: 'en',
                showValidation: false,
                enabled: true,
                controllerFor: (field, index) => controllers.putIfAbsent(
                  '${field.fieldCode}|$index',
                  TextEditingController.new,
                ),
                focusNodeFor: (field, index) => FocusNode(),
                onChanged: () {},
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('role-only severity renders chips, measurement stays out', (
      tester,
    ) async {
      final item = _withFields([
        _severityField(options: const ['MINOR', 'MAJOR']),
        {
          'fieldCode': 'PAD_MM',
          'fieldRole': 'MEASUREMENT',
          'labelEn': 'Pad thickness',
          'inputType': 'NUMBER',
        },
        {
          'fieldCode': 'COLOR',
          'labelEn': 'Colour',
          'inputType': 'TEXT',
          'allowFreeText': true,
        },
      ]);
      await tester.pumpWidget(mount(_controller(item)));
      expect(
        find.byKey(const ValueKey<String>('issue-chip-BRAKE_SEV-single-MINOR')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('issue-chip-BRAKE_SEV-single-MAJOR')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('issue-field-PAD_MM-single')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('issue-field-COLOR-single')),
        findsOneWidget,
      );
    });
  });
}
