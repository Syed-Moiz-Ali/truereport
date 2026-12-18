import 'package:api_client/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/master_library/item_field_option_picker.dart';
import 'package:platform_admin_app/src/features/master_library/item_fields_section.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:reference_data/reference_data.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'item_edit_test.dart';

/// Option-set catalogue the picker can mutate through the real actions layer.
class _PickerApi implements PlatformConfigApi {
  _PickerApi(this.sets);

  final List<OptionSet> sets;
  final List<Map<String, dynamic>> createOptionSetCalls = [];
  final List<Map<String, dynamic>> addOptionValueCalls = [];
  Object? createOptionSetError;
  Object? addOptionValueError;

  @override
  Future<OptionSet> createOptionSet(Map<String, dynamic> body) async {
    if (createOptionSetError != null) throw createOptionSetError!;
    createOptionSetCalls.add(body);
    final created = OptionSet.fromJson(<String, dynamic>{
      'id': 'set-new-${sets.length}',
      ...body,
      'status': body['status'] ?? 'ACTIVE',
      'values': const <Map<String, dynamic>>[],
    });
    sets.add(created);
    return created;
  }

  @override
  Future<OptionValue> addOptionValue(
    String setId,
    Map<String, dynamic> body,
  ) async {
    if (addOptionValueError != null) throw addOptionValueError!;
    addOptionValueCalls.add(body);
    return OptionValue.fromJson(<String, dynamic>{
      'id': 'val-new-${addOptionValueCalls.length}',
      'status': 'ACTIVE',
      ...body,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

OptionSet _set({
  required String code,
  String name = '',
  List<Map<String, dynamic>> values = const <Map<String, dynamic>>[],
  bool canAddValue = false,
  String domainKey = '',
}) {
  final lower = code.toLowerCase();
  return OptionSet.fromJson(<String, dynamic>{
    'id': 'os-$lower',
    'code': code,
    'name': name.isEmpty ? code : name,
    'status': 'ACTIVE',
    'sortOrder': 1,
    'setKind': 'CHECKLIST',
    'domainKey': domainKey,
    'values': [
      for (var i = 0; i < values.length; i++)
        <String, dynamic>{'id': 'v-$lower-$i', 'sortOrder': i, ...values[i]},
    ],
    'capabilities': <String, dynamic>{
      'canCreate': canAddValue,
      'canAddValue': canAddValue,
    },
  });
}

const List<Map<String, dynamic>> _severityValues = <Map<String, dynamic>>[
  <String, dynamic>{'code': 'MINOR', 'label': 'Minor', 'status': 'ACTIVE'},
  <String, dynamic>{
    'code': 'MODERATE',
    'label': 'Moderate',
    'status': 'ACTIVE',
  },
  <String, dynamic>{
    'code': 'CRITICAL',
    'label': 'Critical',
    'status': 'ACTIVE',
  },
];

Future<void> _pumpFields(
  WidgetTester tester, {
  required List<OptionSet> sets,
  required _PickerApi api,
  Size size = const Size(1440, 900),
}) async {
  await pumpShot(
    tester,
    size: size,
    messages: itemEditTestMessages,
    overrides: platformBaseOverrides(
      messages: itemEditTestMessages,
      extra: [
        platformConfigApiProvider.overrideWithValue(api),
        optionSetsProvider.overrideWith((_) async => sets),
        enumsProvider('input-type')
            .overrideWith((_) async => w4eInputTypeRecords),
        enumsProvider('result').overrideWith((_) async => w4dResultRecords),
      ],
    ),
    child: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: IssueFieldsSection(
          fields: w4eFieldsConfig.issueFields,
          optionSets: [
            for (final set in sets)
              if (set.isChecklistCatalog) set,
          ],
          resultOptions: const <String>['PASS', 'DEFECT'],
          editable: true,
          onSave: (_) async {},
        ),
      ),
    ),
  );
}

Future<void> _openPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('issue-field-edit-0')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('issue-field-option-set')));
  await tester.pumpAndSettle();
}

Finder _searchField() => find.descendant(
  of: find.byKey(const Key('issue-field-picker-search')),
  matching: find.byType(TextField),
);

void main() {
  group('picker logic', () {
    test('filters active values and keeps set matches whole', () {
      final set = _set(
        code: 'SEVERITY_TIER',
        name: 'Severity Tier',
        values: [
          ..._severityValues,
          <String, dynamic>{'code': 'OLD', 'label': 'Old', 'status': 'RETIRED'},
        ],
      );
      expect(pickerSetValues(set, '').map((v) => v.code), [
        'MINOR',
        'MODERATE',
        'CRITICAL',
      ]);
      expect(pickerSetValues(set, 'crit').map((v) => v.code), ['CRITICAL']);

      final byName = matchPickerSets([set], query: 'severity');
      expect(byName.single.values.length, 3);
      final byValue = matchPickerSets([set], query: 'minor');
      expect(byValue.single.values.map((v) => v.code), ['MINOR']);
    });

    test('recognises field-scoped sets only for their own field', () {
      final set = _set(code: 'FIELD_SEV', domainKey: 'FIELD:if-1');
      expect(isFieldScopedOptionSet(set, 'if-1'), isTrue);
      expect(isFieldScopedOptionSet(set, 'if-2'), isFalse);
      expect(isFieldScopedOptionSet(set, null), isFalse);
      final groups = matchPickerSets([set], query: '', fieldId: 'if-1');
      expect(groups.single.set.code, 'FIELD_SEV');
    });
  });

  testWidgets('existing values are grouped, searchable and select their set', (
    tester,
  ) async {
    final api = _PickerApi([
      _set(
        code: 'SEVERITY_TIER',
        name: 'Severity Tier',
        values: _severityValues,
      ),
      _set(
        code: 'FLUID_CONDITION',
        name: 'Fluid condition',
        values: [
          <String, dynamic>{
            'code': 'CLEAN',
            'label': 'Clean',
            'status': 'ACTIVE',
          },
        ],
      ),
    ]);
    await _pumpFields(tester, sets: api.sets, api: api);
    await _openPicker(tester);

    expect(find.byKey(const Key('issue-field-option-picker')), findsOneWidget);
    expect(
      find.byKey(const Key('issue-field-picker-set-SEVERITY_TIER')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('issue-field-picker-value-SEVERITY_TIER-CRITICAL')),
      findsOneWidget,
    );

    await tester.enterText(_searchField(), 'crit');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('issue-field-picker-value-SEVERITY_TIER-CRITICAL')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('issue-field-picker-value-SEVERITY_TIER-MINOR')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('issue-field-picker-set-FLUID_CONDITION')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const Key('issue-field-picker-value-SEVERITY_TIER-CRITICAL')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('issue-field-option-picker')), findsNothing);
    expect(find.text('Severity Tier'), findsWidgets);
    expect(find.byKey(const Key('issue-field-allowed-values')), findsOneWidget);
  });

  testWidgets('empty search shows no-results with a clear action', (
    tester,
  ) async {
    final api = _PickerApi([
      _set(
        code: 'SEVERITY_TIER',
        name: 'Severity Tier',
        values: _severityValues,
      ),
    ]);
    await _pumpFields(tester, sets: api.sets, api: api);
    await _openPicker(tester);

    await tester.enterText(_searchField(), 'zzz');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('issue-field-picker-no-results')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('issue-field-picker-clear-search')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('issue-field-picker-set-SEVERITY_TIER')),
      findsOneWidget,
    );
  });

  testWidgets('inline create is capability-gated', (tester) async {
    final api = _PickerApi([
      _set(
        code: 'SEVERITY_TIER',
        name: 'Severity Tier',
        values: _severityValues,
      ),
    ]);
    await _pumpFields(tester, sets: api.sets, api: api);
    await _openPicker(tester);
    expect(
      find.byKey(const Key('issue-field-picker-add-value-SEVERITY_TIER')),
      findsNothing,
    );
  });

  testWidgets('created value is saved through the set and selects it', (
    tester,
  ) async {
    final api = _PickerApi([
      _set(
        code: 'SEVERITY_TIER',
        name: 'Severity Tier',
        values: _severityValues,
        canAddValue: true,
      ),
    ]);
    await _pumpFields(tester, sets: api.sets, api: api);
    await _openPicker(tester);

    await tester.tap(
      find.byKey(const Key('issue-field-picker-add-value-SEVERITY_TIER')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-value-editor-sheet')), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-value-label')),
        matching: find.byType(TextField),
      ),
      'Catastrophic',
    );
    await tester.pumpAndSettle();
    expect(find.text('CATASTROPHIC'), findsOneWidget);

    await tester.tap(find.byKey(const Key('option-value-editor-save')));
    await tester.pumpAndSettle();

    final body = api.addOptionValueCalls.single;
    expect(body['code'], 'CATASTROPHIC');
    expect(body['label'], 'Catastrophic');
    expect(body['sortOrder'], 3);
    // Auto-selected on return: both sheets closed, the set is on the field.
    expect(find.byKey(const Key('option-value-editor-sheet')), findsNothing);
    expect(find.byKey(const Key('issue-field-option-picker')), findsNothing);
    expect(find.byKey(const Key('issue-field-allowed-values')), findsOneWidget);
  });

  testWidgets('create errors stay inline in the value editor', (tester) async {
    final api =
        _PickerApi([
            _set(
              code: 'SEVERITY_TIER',
              name: 'Severity Tier',
              values: _severityValues,
              canAddValue: true,
            ),
          ])
          ..addOptionValueError = const ApiFailure(
            code: 'OPTION_VALUE_EXISTS',
            messageKey: 'error.conflict',
            statusCode: 409,
            detail: 'Option value code already exists in this set',
          );
    await _pumpFields(tester, sets: api.sets, api: api);
    await _openPicker(tester);

    await tester.tap(
      find.byKey(const Key('issue-field-picker-add-value-SEVERITY_TIER')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-value-label')),
        matching: find.byType(TextField),
      ),
      'Minor',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-value-editor-save')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('option-value-editor-sheet')), findsOneWidget);
    expect(find.byKey(const Key('option-value-editor-issues')), findsOneWidget);
    expect(
      find.text('Option value code already exists in this set'),
      findsOneWidget,
    );
    expect(api.addOptionValueCalls, isEmpty);
  });

  testWidgets('empty picker offers creating a new business set', (
    tester,
  ) async {
    final api = _PickerApi([]);
    await _pumpFields(tester, sets: api.sets, api: api);
    await _openPicker(tester);

    expect(find.byKey(const Key('issue-field-picker-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('issue-field-picker-create-set')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-editor-sheet')), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-set-name')),
        matching: find.byType(TextField),
      ),
      'Fluid Condition',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();

    final body = api.createOptionSetCalls.single;
    expect(body['code'], 'FLUID_CONDITION');
    expect(body['name'], 'Fluid Condition');
    expect(body['setKind'], 'BUSINESS');
    expect(find.byKey(const Key('option-set-editor-sheet')), findsNothing);
    expect(find.byKey(const Key('issue-field-option-picker')), findsNothing);
    expect(find.text('FLUID_CONDITION'), findsWidgets);
  });
}
