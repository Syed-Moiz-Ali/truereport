import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/master_library/option_sets_page.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import '../support/overrides.dart';
import 'checklist_test.dart';

final Map<String, String> optionSetsTestMessages = <String, String>{
  ...checklistTestMessages,
  'tab.checklist.optionSets': 'Option sets',
  'tab.optionSets.checklist': 'Checklist',
  'tab.optionSets.statuses': 'Statuses',
  'tab.optionSets.enums': 'Enums',
  'optionSets.checklist.helper': 'Reusable choices for checklist items.',
  'optionSets.statuses.helper': 'Workflow and inspection status families.',
  'optionSets.enums.helper': 'System-owned enumeration catalogs.',
  'filter.optionSets.searchChecklist': 'Search checklist sets',
  'filter.optionSets.searchStatuses': 'Search status sets',
  'filter.optionSets.searchEnums': 'Search enum sets',
  'optionSets.empty.checklist': 'No checklist option sets',
  'optionSets.empty.statuses': 'No status sets',
  'optionSets.empty.enums': 'No enum sets',
  'button.optionSet.add': 'Add set',
  'button.optionValue.add': 'Add value',
  'button.optionValue.edit': 'Edit value',
  'button.retire': 'Retire',
  'button.content.activate': 'Activate',
  'dialog.retire.confirm': 'Retire this item?',
  'section.optionSet.values': 'Values',
  'checklist.optionSets.emptyValues': 'No values in this set yet.',
  'optionSets.backendDefined.badge': 'Backend defined',
  'optionSets.backendDefined.helper':
      'Codes are owned by the backend and cannot be added or retired.',
  'optionSets.codeImmutable': 'Code cannot be changed.',
  'field.item.labelEn': 'Name (English)',
  'field.issue.code': 'Code',
  'field.category.order': 'Order',
  'field.optionValue.label': 'Label (English)',
  'field.optionValue.code': 'Value code',
  'field.optionValue.description': 'Description',
  'page.translationReview.title': 'Translations',
  'reference.tone.success': 'Success',
  'reference.tone.warning': 'Warning',
  'reference.tone.danger': 'Danger',
  'reference.tone.info': 'Info',
  'reference.tone.neutral': 'Neutral',
  'validation.required': 'Required.',
  'empty.title': 'Nothing here',
  'empty.search': 'No matching sets',
  'filter.search': 'Search',
  'button.save': 'Save',
  'button.cancel': 'Cancel',
  'button.edit': 'Edit',
  'button.back': 'Back',
  'button.retry': 'Retry',
  'button.moveUp': 'Move up',
  'button.moveDown': 'Move down',
};

final List<OptionSet> w4gOptionSetsFixture = <OptionSet>[
  OptionSet.fromJson(const <String, dynamic>{
    'id': 'set-1',
    'code': 'FLUID_CONDITION',
    'name': 'Fluid condition',
    'status': 'ACTIVE',
    'sortOrder': 1,
    'setKind': 'CHECKLIST',
    'valuesCount': 2,
    'values': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'val-1',
        'code': 'CLEAN',
        'label': 'Clean',
        'status': 'ACTIVE',
        'sortOrder': 0,
      },
      <String, dynamic>{
        'id': 'val-2',
        'code': 'DARK',
        'label': 'Dark',
        'status': 'ACTIVE',
        'sortOrder': 1,
      },
    ],
  }),
  OptionSet.fromJson(const <String, dynamic>{
    'id': 'set-2',
    'code': 'TYRE_SIDEWALL',
    'name': 'Tyre sidewall',
    'status': 'ACTIVE',
    'sortOrder': 2,
    'setKind': 'CHECKLIST',
    'valuesCount': 1,
    'values': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'val-3',
        'code': 'INTACT',
        'label': 'Intact',
        'status': 'ACTIVE',
        'sortOrder': 0,
      },
    ],
  }),
  OptionSet.fromJson(const <String, dynamic>{
    'id': 'set-status-1',
    'code': 'JOB_STATUS',
    'name': 'Job status',
    'status': 'ACTIVE',
    'sortOrder': 1,
    'setKind': 'STATUS',
    'valuesCount': 2,
    'values': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'st-1',
        'code': 'IN_PROGRESS',
        'label': 'In progress',
        'status': 'ACTIVE',
        'sortOrder': 0,
        'tone': 'info',
        'icon': 'clock',
      },
      <String, dynamic>{
        'id': 'st-2',
        'code': 'APPROVED',
        'label': 'Approved',
        'status': 'ACTIVE',
        'sortOrder': 1,
        'tone': 'success',
        'icon': 'check',
      },
    ],
  }),
  OptionSet.fromJson(const <String, dynamic>{
    'id': 'set-enum-1',
    'code': 'SEVERITY',
    'name': 'Severity',
    'status': 'ACTIVE',
    'sortOrder': 1,
    'setKind': 'ENUM',
    'codeLocked': true,
    'valuesCount': 2,
    'values': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'en-1',
        'code': 'MINOR',
        'label': 'Minor',
        'status': 'ACTIVE',
        'sortOrder': 0,
        'tone': 'warning',
      },
      <String, dynamic>{
        'id': 'en-2',
        'code': 'CRITICAL',
        'label': 'Critical',
        'status': 'ACTIVE',
        'sortOrder': 1,
        'tone': 'danger',
      },
    ],
  }),
];

class _RecordingOptionSetsApi implements PlatformConfigApi {
  _RecordingOptionSetsApi({List<OptionSet>? sets, this.setsError})
    : sets = sets ?? w4gOptionSetsFixture;

  final List<OptionSet> sets;
  final Object? setsError;
  final List<Map<String, dynamic>> createSetCalls = [];
  final List<({String id, Map<String, dynamic> body})> updateSetCalls = [];
  final List<String> retireSetCalls = [];
  final List<({String setId, Map<String, dynamic> body})> addValueCalls = [];
  final List<({String setId, String valueId, Map<String, dynamic> body})>
  updateValueCalls = [];
  final List<({String setId, String valueId})> retireValueCalls = [];

  @override
  Future<List<OptionSet>> optionSets() async {
    if (setsError != null) throw setsError!;
    return sets;
  }

  @override
  Future<OptionSet> createOptionSet(Map<String, dynamic> body) async {
    createSetCalls.add(body);
    return OptionSet(
      id: 'set-new',
      code: body['code'] as String,
      name: body['name'] as String,
      status: 'ACTIVE',
      sortOrder: body['sortOrder'] as int? ?? 0,
      values: const [],
      kind: OptionSetKind.parse(body['setKind']),
    );
  }

  @override
  Future<OptionSet> updateOptionSet(String id, Map<String, dynamic> body) async {
    updateSetCalls.add((id: id, body: body));
    return sets.first;
  }

  @override
  Future<OptionSet> retireOptionSet(String id) async {
    retireSetCalls.add(id);
    return sets.first;
  }

  @override
  Future<OptionValue> addOptionValue(
    String setId,
    Map<String, dynamic> body,
  ) async {
    addValueCalls.add((setId: setId, body: body));
    return OptionValue(
      id: 'val-new',
      code: body['code'] as String,
      label: body['label'] as String,
      status: 'ACTIVE',
      sortOrder: body['sortOrder'] as int? ?? 0,
      metadataJson: '',
    );
  }

  @override
  Future<OptionValue> updateOptionValue(
    String setId,
    String valueId,
    Map<String, dynamic> body,
  ) async {
    updateValueCalls.add((setId: setId, valueId: valueId, body: body));
    return OptionValue(
      id: valueId,
      code: body['code'] as String,
      label: body['label'] as String,
      status: 'ACTIVE',
      sortOrder: body['sortOrder'] as int? ?? 0,
      metadataJson: '',
    );
  }

  @override
  Future<OptionValue> retireOptionValue(
    String setId,
    String valueId, {
    String? replacementCode,
  }) async {
    retireValueCalls.add((setId: setId, valueId: valueId));
    return sets.first.values.first;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> _pumpOptionSetsRouter(
  WidgetTester tester, {
  required Size size,
  required _RecordingOptionSetsApi api,
  String initialLocation = '/checklist/option-sets',
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/checklist/option-sets',
        builder: (_, state) => inShell(
          '/checklist/option-sets',
          OptionSetsPage(
            initialTab: state.uri.queryParameters['tab'],
            initialSetId: state.uri.queryParameters['set'],
            initialQuery: state.uri.queryParameters['q'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/configuration/translations',
        builder: (_, _) => const Scaffold(body: Text('TRANSLATIONS')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: [
        ...platformBaseOverrides(
          messages: optionSetsTestMessages,
          extra: [
            platformConfigApiProvider.overrideWithValue(api),
            optionSetsProvider.overrideWith((_) => api.optionSets()),
          ],
        ),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(optionSetsTestMessages),
        child: MaterialApp.router(
          locale: locale,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('kind tabs sync ?tab= URL and master-detail updates ?set=', (
    tester,
  ) async {
    final api = _RecordingOptionSetsApi();
    final router = await _pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    expect(find.byKey(const Key('option-set-row-FLUID_CONDITION')), findsOneWidget);
    expect(find.byKey(const Key('option-values-pane-set-1')), findsOneWidget);
    final addValueButton = tester.widget<PtButton>(
      find.byKey(const Key('option-value-add')),
    );
    expect(addValueButton.variant, PtButtonVariant.tonal);

    await tester.tap(find.byKey(const Key('option-set-row-TYRE_SIDEWALL')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-values-pane-set-2')), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.queryParameters['set'], 'set-2');

    await tester.tap(find.text('Statuses (1)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-row-JOB_STATUS')), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.queryParameters['tab'], 'statuses');

    await tester.tap(find.text('Enums (1)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-row-SEVERITY')), findsOneWidget);
    expect(find.byKey(const Key('option-set-backend-defined-SEVERITY')), findsOneWidget);
    expect(find.byKey(const Key('option-value-add')), findsNothing);
    expect(find.byKey(const Key('option-value-retire-MINOR')), findsNothing);
  });

  testWidgets('set CRUD: add with auto-slug, edit, and retire with confirm', (
    tester,
  ) async {
    final api = _RecordingOptionSetsApi();
    await _pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    // Add set
    await tester.tap(find.byKey(const Key('option-set-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-set-name')),
        matching: find.byType(TextField),
      ),
      'Brake Fluid Grade',
    );
    await tester.pumpAndSettle();
    expect(find.text('BRAKE_FLUID_GRADE'), findsOneWidget);
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();

    expect(api.createSetCalls.length, 1);
    expect(api.createSetCalls.first['code'], 'BRAKE_FLUID_GRADE');
    expect(api.createSetCalls.first['name'], 'Brake Fluid Grade');
    expect(api.createSetCalls.first['setKind'], 'CHECKLIST');

    // Edit set
    await tester.tap(find.byKey(const Key('option-set-edit-FLUID_CONDITION')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-set-name')),
        matching: find.byType(TextField),
      ),
      'Fluid condition v2',
    );
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();
    expect(api.updateSetCalls.length, 1);
    expect(api.updateSetCalls.first.id, 'set-1');
    expect(api.updateSetCalls.first.body['name'], 'Fluid condition v2');

    // Retire set
    await tester.tap(find.byKey(const Key('option-set-retire-TYRE_SIDEWALL')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-set-retire-confirm')));
    await tester.pumpAndSettle();
    expect(api.retireSetCalls, ['set-2']);
  });

  testWidgets('value CRUD, auto-slug, reorder, and retire', (tester) async {
    final api = _RecordingOptionSetsApi();
    await _pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    // Add value
    await tester.tap(find.byKey(const Key('option-value-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-value-label')),
        matching: find.byType(TextField),
      ),
      'Milky Emulsion',
    );
    await tester.pumpAndSettle();
    expect(find.text('MILKY_EMULSION'), findsOneWidget);
    await tester.tap(find.byKey(const Key('option-value-editor-save')));
    await tester.pumpAndSettle();
    expect(api.addValueCalls.length, 1);
    expect(api.addValueCalls.first.body['code'], 'MILKY_EMULSION');

    // Edit value (code locked)
    await tester.tap(find.byKey(const Key('option-value-edit-CLEAN')));
    await tester.pumpAndSettle();
    expect(find.text('Code cannot be changed.'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-value-label')),
        matching: find.byType(TextField),
      ),
      'Clear & Clean',
    );
    await tester.tap(find.byKey(const Key('option-value-editor-save')));
    await tester.pumpAndSettle();
    expect(api.updateValueCalls.length, 1);
    expect(api.updateValueCalls.first.valueId, 'val-1');
    expect(api.updateValueCalls.first.body['code'], 'CLEAN');

    // Reorder value
    await tester.tap(find.byKey(const Key('option-value-move-down-CLEAN')));
    await tester.pumpAndSettle();
    expect(api.updateValueCalls.length, 3);

    // Retire value
    await tester.tap(find.byKey(const Key('option-value-retire-DARK')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-value-retire-confirm')));
    await tester.pumpAndSettle();
    expect(api.retireValueCalls.length, 1);
    expect(api.retireValueCalls.first.valueId, 'val-2');
  });

  testWidgets('phone opens full-height values sheet and floating add set', (
    tester,
  ) async {
    final api = _RecordingOptionSetsApi();
    await _pumpOptionSetsRouter(
      tester,
      size: const Size(390, 844),
      api: api,
    );

    expect(find.byType(PtFloatingAction), findsOneWidget);
    await tester.tap(find.byKey(const Key('option-set-row-FLUID_CONDITION')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-values-sheet')), findsOneWidget);
    expect(find.byKey(const Key('option-value-row-CLEAN')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('option-set-sheet-back')));
    await tester.tap(find.byKey(const Key('option-set-sheet-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-values-sheet')), findsNothing);
  });

  testWidgets('empty, no-results, error retry, RTL, and 200% scale', (
    tester,
  ) async {
    final errorApi = _RecordingOptionSetsApi(
      setsError: const AppFailure(
        statusCode: 500,
        code: 'ERR',
        messageKey: 'error.generic',
      ),
    );
    await _pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: errorApi,
    );
    expect(find.byKey(const Key('option-sets-error')), findsOneWidget);

    final emptyApi = _RecordingOptionSetsApi(sets: const []);
    await _pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: emptyApi,
    );
    expect(find.byKey(const Key('option-sets-empty-kind')), findsOneWidget);

    final api = _RecordingOptionSetsApi();
    await _pumpOptionSetsRouter(
      tester,
      size: const Size(390, 844),
      api: api,
      locale: const Locale('ar'),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-sets-search')),
        matching: find.byType(TextField),
      ),
      'zzzzzz',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-sets-no-results')), findsOneWidget);
    await tester.tap(find.byKey(const Key('option-sets-clear-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-row-FLUID_CONDITION')), findsOneWidget);
  });
}
