import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/master_library/option_sets_list.dart';
import 'package:platform_admin_app/src/features/master_library/option_sets_page.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';

final Map<String, String> optionSetsTestMessages = <String, String>{
  'tab.checklist.optionSets': 'Option sets',
  'tab.checklist.issueOptions': 'Issue Options',
  'tab.optionSets.checklist': 'Checklist',
  'tab.optionSets.statuses': 'Statuses',
  'tab.optionSets.enums': 'Enums',
  'page.issueOptions.helper': 'Option sets define the choices technicians pick when reporting an issue.',
  'filter.optionSets.search': 'Search option sets',
  'filter.content.all': 'All',
  'filter.content.active': 'Active',
  'checklist.status.active': 'Active',
  'checklist.status.draft': 'Draft',
  'checklist.status.retired': 'Retired',
  'button.clearFilters': 'Clear filters',
  'button.optionSet.add': 'Add option set',
  'button.optionValue.add': 'Add value',
  'button.optionValue.edit': 'Edit value',
  'button.retire': 'Retire',
  'button.content.activate': 'Activate',
  'dialog.retire.confirm': 'Retire this item?',
  'section.optionSet.values': 'Values',
  'checklist.optionSets.emptyValues': 'No option values configured yet.',
  'checklist.optionSets.emptyTitle': 'No option sets yet',
  'checklist.optionSets.emptyBody': 'Option sets provide standardized selection choices for inspection items.',
  'optionSets.backendDefined.badge': 'Backend-defined',
  'optionSets.backendDefined.helper':
      'Codes are fixed by the backend. You can edit labels and order.',
  'taxonomy.statuses.subtitle': 'Platform-owned lifecycle statuses by type.',
  'taxonomy.enums.subtitle':
      'Platform-owned role, severity, result, grade and unit enums.',
  'optionSets.codeImmutable': 'Codes cannot be changed after creation.',
  'field.item.labelEn': 'Label (English)',
  'field.issue.code': 'Field code',
  'field.category.order': 'Order',
  'field.optionValue.label': 'Label',
  'field.optionValue.code': 'Value code',
  'page.translationReview.title': 'Translations',
  'reference.errorExists': 'That code already exists.',
  'reference.tone.success': 'Success',
  'reference.tone.warning': 'Warning',
  'reference.tone.danger': 'Danger',
  'reference.tone.info': 'Info',
  'reference.tone.neutral': 'Neutral',
  'validation.required': 'Required',
  'empty.title': 'No data yet',
  'empty.search': 'No results',
  'filter.search': 'Search',
  'button.save': 'Save',
  'button.cancel': 'Cancel',
  'button.edit': 'Edit',
  'button.back': 'Back',
  'button.retry': 'Retry',
  'button.moveUp': 'Move up',
  'button.moveDown': 'Move down',
  'button.copy': 'Copy',
  'button.delete': 'Delete',
  'auditSort': 'Sort',
  'label.details': 'Details',
  'activity.entity.workshop': 'Workshop',
  'page.languages.app.common': 'Shared',
};

Map<String, dynamic> capabilities({
  bool canCreate = true,
  bool canEdit = true,
  bool canRetire = true,
  bool canAddValue = true,
  bool canEditValue = true,
  bool canRetireValue = true,
  bool canReorderValues = true,
  bool canDuplicate = true,
  String lockedReason = '',
}) => <String, dynamic>{
  'canCreate': canCreate,
  'canEdit': canEdit,
  'canRetire': canRetire,
  'canAddValue': canAddValue,
  'canEditValue': canEditValue,
  'canRetireValue': canRetireValue,
  'canReorderValues': canReorderValues,
  'canDuplicate': canDuplicate,
  'lockedReason': lockedReason,
};

final Map<String, dynamic> ownerCapabilities = capabilities();
final Map<String, dynamic> backendCapabilities = capabilities(
  canCreate: false,
  canEdit: false,
  canRetire: false,
  canAddValue: false,
  canEditValue: false,
  canRetireValue: false,
  canReorderValues: false,
  canDuplicate: false,
  lockedReason: 'BACKEND_DEFINED',
);
final Map<String, dynamic> codesLockedCapabilities = capabilities(
  canEdit: false,
  canRetire: false,
  canAddValue: false,
  canRetireValue: false,
  canDuplicate: false,
  lockedReason: 'CODES_LOCKED',
);
final Map<String, dynamic> readOnlyCapabilities = capabilities(
  canCreate: false,
  canEdit: false,
  canRetire: false,
  canAddValue: false,
  canEditValue: false,
  canRetireValue: false,
  canReorderValues: false,
  canDuplicate: false,
  lockedReason: 'READ_ONLY_ROLE',
);

OptionSet optionSetFixture({
  required String id,
  required String code,
  required String name,
  String kind = 'CHECKLIST',
  String status = 'ACTIVE',
  bool codeLocked = false,
  String organisationId = '',
  Map<String, dynamic>? capabilities,
  Map<String, Map<String, String>> translations = const {},
  List<Map<String, dynamic>> values = const [],
}) => OptionSet.fromJson(<String, dynamic>{
  'id': id,
  'code': code,
  'name': name,
  'status': status,
  'sortOrder': 1,
  'setKind': kind,
  'codeLocked': codeLocked,
  'organisationId': organisationId,
  'valuesCount': values.length,
  'translations': translations,
  'capabilities': capabilities ?? ownerCapabilities,
  'values': values,
});

List<Map<String, dynamic>> valueRows(List<String> codes) =>
    <Map<String, dynamic>>[
      for (var i = 0; i < codes.length; i++)
        <String, dynamic>{
          'id': 'val-$i',
          'code': codes[i],
          'label': codes[i].toLowerCase(),
          'status': 'ACTIVE',
          'sortOrder': i,
        },
    ];

final List<OptionSet> optionSetsFixture = <OptionSet>[
  optionSetFixture(
    id: 'set-1',
    code: 'FLUID_CONDITION',
    name: 'Fluid condition',
    translations: const {
      'name': {'ar': 'حالة السائل'},
    },
    values: valueRows(const ['CLEAN', 'DARK']),
  ),
  optionSetFixture(
    id: 'set-2',
    code: 'TYRE_SIDEWALL',
    name: 'Tyre sidewall',
    status: 'DRAFT',
    values: valueRows(const ['INTACT']),
  ),
  optionSetFixture(
    id: 'set-status-1',
    code: 'JOB_STATUS',
    name: 'Job status',
    kind: 'STATUS',
    capabilities: backendCapabilities,
    values: valueRows(const ['IN_PROGRESS', 'APPROVED']),
  ),
  optionSetFixture(
    id: 'set-enum-1',
    code: 'SEVERITY',
    name: 'Severity',
    kind: 'ENUM',
    codeLocked: true,
    capabilities: codesLockedCapabilities,
    values: valueRows(const ['MINOR', 'CRITICAL']),
  ),
];

/// In-memory PlatformConfigApi for the option-set suites.
///
/// Public so the flows and shots suites can extend the same fixtures.
class RecordingOptionSetsApi implements PlatformConfigApi {
  RecordingOptionSetsApi({List<OptionSet>? sets, this.setsError})
    : sets = sets ?? optionSetsFixture;

  final List<OptionSet> sets;
  final Object? setsError;
  Object? createError;
  final List<Map<String, dynamic>> createSetCalls = [];
  final List<({String id, Map<String, dynamic> body})> updateSetCalls = [];
  final List<String> retireSetCalls = [];
  final List<({String setId, Map<String, dynamic> body})> addValueCalls = [];
  final List<({String setId, String valueId, Map<String, dynamic> body})>
  updateValueCalls = [];
  final List<({String setId, String valueId})> retireValueCalls = [];
  final List<({String setId, List<String> ids})> reorderCalls = [];

  @override
  Future<List<OptionSet>> optionSets() async {
    if (setsError != null) throw setsError!;
    return sets;
  }

  @override
  Future<OptionSet> createOptionSet(Map<String, dynamic> body) async {
    createSetCalls.add(body);
    if (createError != null) throw createError!;
    return OptionSet(
      id: 'set-new',
      code: (body['code'] as String?) ?? 'GENERATED',
      name: body['name'] as String,
      status: 'ACTIVE',
      sortOrder: body['sortOrder'] as int? ?? 0,
      values: const [],
      kind: OptionSetKind.parse(body['setKind']),
    );
  }

  @override
  Future<OptionSet> updateOptionSet(
    String id,
    Map<String, dynamic> body,
  ) async {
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
      code: body['code'] as String? ?? 'CODE',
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
  Future<List<OptionValue>> reorderOptionValues(
    String setId,
    List<String> ids,
  ) async {
    reorderCalls.add((setId: setId, ids: ids));
    return sets.first.values;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> pumpOptionSetsRouter(
  WidgetTester tester, {
  required Size size,
  required RecordingOptionSetsApi api,
  String initialLocation = '/checklist/option-sets',
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Session? session,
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
            initialKind: state.uri.queryParameters['kind'],
            initialStatus: state.uri.queryParameters['status'],
            initialScope: state.uri.queryParameters['scope'],
            initialSort: state.uri.queryParameters['sort'],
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
          session: session ?? fixturePlatformSession,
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
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Finder _input(Key key) =>
    find.descendant(of: find.byKey(key), matching: find.byType(TextField));

List<String> _rowCodes(WidgetTester tester) => tester
    .widgetList<OptionSetRow>(find.byType(OptionSetRow))
    .map((row) => row.set.code)
    .toList();

void main() {
  testWidgets('kind/status filters, search and sort sync the URL', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi();
    final router = await pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    expect(_rowCodes(tester), [
      'FLUID_CONDITION',
      'JOB_STATUS',
      'SEVERITY',
      'TYRE_SIDEWALL',
    ]);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('option-sets-kind-filter')),
        matching: find.text('Statuses'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_rowCodes(tester), ['JOB_STATUS']);
    expect(
      router.routeInformationProvider.value.uri.queryParameters['kind'],
      'statuses',
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('option-sets-kind-filter')),
        matching: find.text('All'),
      ),
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('option-sets-status-filter')),
        matching: find.text('Draft'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_rowCodes(tester), ['TYRE_SIDEWALL']);

    await tester.tap(find.byKey(const Key('option-sets-clear-filters')));
    await tester.pumpAndSettle();
    expect(_rowCodes(tester).length, 4);

    await tester.enterText(_input(const Key('option-sets-search')), 'severity');
    await tester.pumpAndSettle();
    expect(_rowCodes(tester), ['SEVERITY']);
    expect(
      router.routeInformationProvider.value.uri.queryParameters['q'],
      'severity',
    );

    await tester.tap(find.byKey(const Key('option-sets-clear-filters')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-sets-sort')));
    await tester.pumpAndSettle();
    expect(_rowCodes(tester), [
      'TYRE_SIDEWALL',
      'SEVERITY',
      'JOB_STATUS',
      'FLUID_CONDITION',
    ]);
    expect(
      router.routeInformationProvider.value.uri.queryParameters['sort'],
      'desc',
    );
    expect(
      find.byKey(const Key('option-sets-scope-filter')),
      findsNothing,
      reason: 'one scope cannot be filtered',
    );
  });

  testWidgets('scope filter appears for mixed ownership and filters the list', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi(
      sets: [
        optionSetFixture(id: 'set-g', code: 'GLOBAL_SET', name: 'Global set'),
        optionSetFixture(
          id: 'set-t',
          code: 'TENANT_SET',
          name: 'Tenant set',
          organisationId: '0198f0a0-0000-7000-8000-00000000000a',
        ),
      ],
    );
    final router = await pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    expect(find.byKey(const Key('option-sets-scope-filter')), findsOneWidget);
    expect(_rowCodes(tester), ['GLOBAL_SET', 'TENANT_SET']);
    expect(
      find.byKey(const Key('option-set-tenant-TENANT_SET')),
      findsOneWidget,
      reason: 'tenant-owned sets carry the ownership pill',
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('option-sets-scope-filter')),
        matching: find.text('Workshop'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_rowCodes(tester), ['TENANT_SET']);
    expect(
      router.routeInformationProvider.value.uri.queryParameters['scope'],
      'tenant',
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('option-sets-scope-filter')),
        matching: find.text('Shared'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_rowCodes(tester), ['GLOBAL_SET']);
  });

  testWidgets('legacy ?tab= deep link maps onto the kind filter', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/option-sets?tab=statuses',
    );
    expect(_rowCodes(tester), ['JOB_STATUS']);
  });

  testWidgets('dependency details stay collapsed until asked', (tester) async {
    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);

    expect(find.byKey(const Key('option-set-details-body')), findsNothing);
    await tester.tap(find.byKey(const Key('option-set-details-toggle')));
    await tester.pumpAndSettle();
    final body = find.byKey(const Key('option-set-details-body'));
    expect(body, findsOneWidget);
    expect(
      find.descendant(of: body, matching: find.text('1/3')),
      findsOneWidget,
    );
  });

  testWidgets('actions follow the capabilities DTO, never a client lock list', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);

    // Owner-managed business set: every write action is offered.
    await tester.tap(find.byKey(const Key('option-set-row-FLUID_CONDITION')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-edit')), findsOneWidget);
    expect(find.byKey(const Key('option-set-duplicate')), findsOneWidget);
    expect(find.byKey(const Key('option-value-add')), findsOneWidget);
    expect(find.byKey(const Key('option-set-retire')), findsOneWidget);

    // Backend-defined family: no write action, reason shown.
    await tester.tap(find.byKey(const Key('option-set-row-JOB_STATUS')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-edit')), findsNothing);
    expect(find.byKey(const Key('option-set-duplicate')), findsNothing);
    expect(find.byKey(const Key('option-value-add')), findsNothing);
    expect(find.byKey(const Key('option-set-retire')), findsNothing);
    expect(find.byKey(const Key('option-set-locked-banner')), findsOneWidget);
    expect(
      find.byKey(const Key('option-set-backend-defined-JOB_STATUS')),
      findsOneWidget,
    );

    // Codes-locked catalogue: labels/order editable, add/retire not.
    await tester.tap(find.byKey(const Key('option-set-row-SEVERITY')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-edit')), findsNothing);
    expect(find.byKey(const Key('option-value-add')), findsNothing);
    expect(find.byKey(const Key('option-value-edit-MINOR')), findsOneWidget);
    expect(
      find.byKey(const Key('option-value-move-down-MINOR')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('option-value-retire-MINOR')), findsNothing);
    expect(find.byKey(const Key('option-set-locked-banner')), findsOneWidget);
  });

  testWidgets('read-only role hides actions and explains the permission', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi(
      sets: [
        optionSetFixture(
          id: 'set-ro',
          code: 'RO_SET',
          name: 'Read only set',
          capabilities: readOnlyCapabilities,
          values: valueRows(const ['ONE']),
        ),
      ],
    );
    await pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      session: platformSessionWithSubRole('PLATFORM_SUPPORT_RO'),
    );
    expect(find.byKey(const Key('option-set-add')), findsNothing);
    expect(find.byKey(const Key('option-set-edit')), findsNothing);
    // The lock is the caller's role, never a claim that the set is backend-owned.
    expect(find.byKey(const Key('option-set-locked-banner')), findsOneWidget);
    expect(
      find.text('Only Platform Admin can change reference data.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('option-set-backend-defined-RO_SET')),
      findsNothing,
    );
  });

  testWidgets('create is BUSINESS-only with values and translations', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);

    await tester.tap(find.byKey(const Key('option-set-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-kind')), findsNothing);

    await tester.enterText(
      _input(const Key('option-set-name')),
      'Brake Fluid Grade',
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      _input(const Key('option-set-translation-ar')),
      'درجة سائل الفرامل',
    );
    await tester.tap(find.byKey(const Key('option-set-draft-value-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-set-draft-value-0')),
        matching: find.byType(TextField),
      ),
      'Low',
    );
    await tester.tap(find.byKey(const Key('option-set-draft-value-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-set-draft-value-1')),
        matching: find.byType(TextField),
      ),
      'Full',
    );
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();

    expect(api.createSetCalls.length, 1);
    expect(
      api.createSetCalls.first['code'],
      '',
      reason: 'DEC-01: the backend generates the set code',
    );
    expect(api.createSetCalls.first['setKind'], 'BUSINESS');
    expect(
      (api.createSetCalls.first['translations'] as Map)['name'],
      containsPair('ar', 'درجة سائل الفرامل'),
    );
    expect(api.addValueCalls.length, 2);
    expect(api.addValueCalls[0].body['code'], '');
    expect(api.addValueCalls[0].body['sortOrder'], 0);
    expect(api.addValueCalls[1].body['code'], '');
    expect(api.addValueCalls[1].body['sortOrder'], 1);
  });

  testWidgets('a duplicate name still reaches the server, which owns codes', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);
    await tester.tap(find.byKey(const Key('option-set-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      _input(const Key('option-set-name')),
      'Fluid condition',
    );
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();
    // DEC-01: no client-side code collision check - the backend generates
    // distinct codes, so the create is submitted.
    expect(api.createSetCalls.length, 1);
  });

  testWidgets('422 field issues render inline on their field', (tester) async {
    final api = RecordingOptionSetsApi()
      ..createError = const ApiFailure(
        code: 'NAME_REQUIRED',
        messageKey: 'error.validation.failed',
        statusCode: 422,
        errors: [
          {
            'field': 'name',
            'code': 'REQUIRED',
            'messageKey': '',
            'messageEn': 'Name is required.',
          },
        ],
      );
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);
    await tester.tap(find.byKey(const Key('option-set-add')));
    await tester.pumpAndSettle();
    await tester.enterText(_input(const Key('option-set-name')), 'Anything');
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();
    expect(find.text('Name is required.'), findsOneWidget);
    expect(find.byKey(const Key('option-set-editor-issues')), findsNothing);
    expect(find.byKey(const Key('option-set-editor-sheet')), findsOneWidget);
  });

  testWidgets('backend-defined 422 shows the truthful server message', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi()
      ..createError = const ApiFailure(
        code: 'OPTION_SET_BACKEND_DEFINED',
        messageKey: 'error.validation.failed',
        statusCode: 422,
        detail: 'STATUS option sets are backend-defined and cannot be created by clients',
      );
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);
    await tester.tap(find.byKey(const Key('option-set-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      _input(const Key('option-set-name')),
      'Status thing',
    );
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('backend-defined'), findsOneWidget);
  });

  testWidgets('duplicate previews the copy, then copies active values', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);
    await tester.tap(find.byKey(const Key('option-set-row-FLUID_CONDITION')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-set-duplicate')));
    await tester.pumpAndSettle();

    // Preview first: nothing is written before the user confirms.
    expect(find.byKey(const Key('option-set-duplicate-sheet')), findsOneWidget);
    expect(find.text('FLUID_CONDITION_COPY'), findsNothing);
    expect(find.byKey(const Key('option-set-duplicate-code')), findsOneWidget);
    expect(api.createSetCalls, isEmpty);

    await tester.tap(find.byKey(const Key('option-set-duplicate-confirm')));
    await tester.pumpAndSettle();
    expect(api.createSetCalls.length, 1);
    expect(
      api.createSetCalls.first.containsKey('code'),
      isFalse,
      reason: 'DEC-01: the backend mints the code',
    );
    expect(api.createSetCalls.first['copyOf'], 'set-1');
    expect(api.createSetCalls.first['setKind'], 'BUSINESS');
    expect(api.addValueCalls.length, 2);
    expect(api.addValueCalls[0].body['code'], 'CLEAN');
  });

  testWidgets('value add, edit, reorder and retire use real endpoints', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);

    await tester.tap(find.byKey(const Key('option-value-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      _input(const Key('option-value-label')),
      'Milky Emulsion',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-value-editor-save')));
    await tester.pumpAndSettle();
    expect(api.addValueCalls.length, 1);
    expect(api.addValueCalls.first.body['code'], '');

    await tester.tap(find.byKey(const Key('option-value-edit-CLEAN')));
    await tester.pumpAndSettle();
    expect(
      find.text('Codes cannot be changed after creation.'),
      findsOneWidget,
    );
    await tester.enterText(
      _input(const Key('option-value-label')),
      'Clear & Clean',
    );
    await tester.tap(find.byKey(const Key('option-value-editor-save')));
    await tester.pumpAndSettle();
    expect(api.updateValueCalls.length, 1);
    expect(api.updateValueCalls.first.valueId, 'val-0');
    expect(api.updateValueCalls.first.body['label'], 'Clear & Clean');

    await tester.tap(find.byKey(const Key('option-value-move-down-CLEAN')));
    await tester.pumpAndSettle();
    expect(api.reorderCalls.length, 1);
    expect(api.reorderCalls.first.ids, ['DARK', 'CLEAN']);

    await tester.tap(find.byKey(const Key('option-value-retire-DARK')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-value-retire-confirm')));
    await tester.pumpAndSettle();
    expect(api.retireValueCalls.length, 1);
  });

  testWidgets('set edit and retire stay on the capability path', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);

    await tester.tap(find.byKey(const Key('option-set-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      _input(const Key('option-set-name')),
      'Fluid condition v2',
    );
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();
    expect(api.updateSetCalls.length, 1);
    expect(api.updateSetCalls.first.id, 'set-1');
    expect(api.updateSetCalls.first.body['name'], 'Fluid condition v2');

    await tester.tap(find.byKey(const Key('option-set-retire')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-set-retire-confirm')));
    await tester.pumpAndSettle();
    expect(api.retireSetCalls, ['set-1']);
  });

  testWidgets('phone uses the values sheet, desktop keeps the master-detail', (
    tester,
  ) async {
    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(tester, size: const Size(390, 844), api: api);

    expect(find.byKey(const Key('option-set-values-sheet')), findsNothing);
    await tester.tap(find.byKey(const Key('option-set-row-FLUID_CONDITION')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-values-sheet')), findsOneWidget);
    expect(find.byKey(const Key('option-value-row-CLEAN')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('option-set-sheet-back')));
    await tester.tap(find.byKey(const Key('option-set-sheet-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-values-sheet')), findsNothing);
  });

  testWidgets('empty, error retry, RTL and 200% scale stay intact', (
    tester,
  ) async {
    final errorApi = RecordingOptionSetsApi(
      setsError: const AppFailure(
        statusCode: 500,
        code: 'ERR',
        messageKey: 'error.generic',
      ),
    );
    await pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: errorApi,
    );
    expect(find.byKey(const Key('option-sets-error')), findsOneWidget);

    final emptyApi = RecordingOptionSetsApi(sets: const []);
    await pumpOptionSetsRouter(
      tester,
      size: const Size(1440, 900),
      api: emptyApi,
    );
    expect(find.byKey(const Key('option-sets-empty')), findsOneWidget);

    final api = RecordingOptionSetsApi();
    await pumpOptionSetsRouter(
      tester,
      size: const Size(390, 844),
      api: api,
      locale: const Locale('ar'),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    await tester.enterText(_input(const Key('option-sets-search')), 'zzzzzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-sets-no-results')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('option-sets-clear-search')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-sets-clear-search')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('option-set-row-FLUID_CONDITION')),
      findsOneWidget,
    );
  });
}
