import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/documents/document_types_page.dart';
import 'package:platform_admin_app/src/features/governance/config_health_page.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import '../support/live_region_probe.dart';
import '../support/overrides.dart';
import 'checklist_test.dart';

final Map<String, String> w6TestMessages = <String, String>{
  ...checklistTestMessages,
  'page.documentTypes.title': 'Document types',
  'section.reports.documents': 'Required report documents',
  'button.documentType.add': 'Add document type',
  'button.content.activate': 'Active',
  'button.retire': 'Retire',
  'dialog.retire.confirm': 'Retire this document type?',
  'field.item.labelEn': 'Name (English)',
  'field.issue.code': 'Code',
  'validation.required': 'Required',
  'empty.title': 'No document types yet',
  'button.save': 'Save',
  'button.cancel': 'Cancel',
  'button.edit': 'Edit',
  'button.back': 'Back',
  'button.retry': 'Retry',
  'button.refresh': 'Refresh',
  'button.moveUp': 'Move up',
  'button.moveDown': 'Move down',
  'filter.all': 'All',
  'status.healthy': 'Healthy',
  'checklist.health.allHealthyTitle': 'All configuration checks pass',
  'checklist.health.allHealthyBody': 'Your catalog is consistent and ready.',
  'checklist.health.totalChecks': 'Total checks',
  'checklist.health.issuesFound': 'Issues found',
  'checklist.health.issuesOne': '{count} issue found',
  'checklist.health.issuesMany': '{count} issues found',
  'checklist.health.affectedCount': '{count} affected',
  'button.health.review': 'Fix',
};

final List<ReportDocumentType> w6DocumentTypesFixture = <ReportDocumentType>[
  ReportDocumentType.fromJson(const <String, dynamic>{
    'id': 'dt-1',
    'code': 'VEHICLE_REGISTRATION',
    'name': 'Vehicle registration',
    'status': 'ACTIVE',
    'required': true,
    'sortOrder': 1,
  }),
  ReportDocumentType.fromJson(const <String, dynamic>{
    'id': 'dt-2',
    'code': 'INSURANCE_CARD',
    'name': 'Insurance card',
    'status': 'DRAFT',
    'required': false,
    'sortOrder': 2,
  }),
];

final ConfigHealth w6UnhealthyFixture = ConfigHealth.fromJson(
  const <String, dynamic>{
    'healthy': false,
    'checks': <Map<String, dynamic>>[
      <String, dynamic>{
        'code': 'SAFETY_EVIDENCE',
        'severity': 'ERROR',
        'tone': 'danger',
        'entityType': 'ITEM',
        'messageEn': '2 safety items are missing photo evidence rules.',
        'messageAr': '2 safety items are missing photo evidence rules.',
        'affected': 2,
        'references': <String>['ENG_OIL', 'BRK_PAD', 'TYRE_TREAD', 'SUSP_ARM'],
      },
      <String, dynamic>{
        'code': 'RETIRED_OPTIONS',
        'severity': 'WARN',
        'tone': 'warning',
        'entityType': 'OPTION_SET',
        'messageEn': '1 option set uses a retired value.',
        'messageAr': '1 option set uses a retired value.',
        'affected': 1,
        'references': <String>['FLUID_GRADE'],
      },
      <String, dynamic>{
        'code': 'CUSTOM_UNKNOWN',
        'severity': 'INFO',
        'tone': 'neutral',
        'entityType': 'UNKNOWN_TYPE',
        'messageEn': 'Informational notice.',
        'messageAr': 'Informational notice.',
        'affected': 1,
        'references': <String>[],
      },
    ],
  },
);

final ConfigHealth w6HealthyFixture = ConfigHealth.fromJson(
  const <String, dynamic>{
    'healthy': true,
    'checks': <Map<String, dynamic>>[
      <String, dynamic>{
        'code': 'PUBLISHED_ITEMS',
        'severity': 'OK',
        'tone': 'success',
        'entityType': 'ITEM',
        'messageEn': 'All active templates reference published items.',
        'messageAr': 'All active templates reference published items.',
        'affected': 0,
        'references': <String>[],
      },
    ],
  },
);

class _RecordingW6Api implements PlatformConfigApi {
  _RecordingW6Api({
    List<ReportDocumentType>? docTypes,
    ConfigHealth? health,
    this.docTypesError,
  }) : docTypes = docTypes ?? w6DocumentTypesFixture,
       health = health ?? w6UnhealthyFixture;

  final List<ReportDocumentType> docTypes;
  ConfigHealth health;
  final Object? docTypesError;

  final List<Map<String, dynamic>> createDocCalls = [];
  final List<({String id, Map<String, dynamic> body})> updateDocCalls = [];
  final List<String> retireDocCalls = [];
  final List<List<String>> reorderDocCalls = [];

  @override
  Future<List<ReportDocumentType>> documentTypes() async {
    if (docTypesError != null) throw docTypesError!;
    return docTypes;
  }

  @override
  Future<ReportDocumentType> createDocumentType(
    Map<String, dynamic> body,
  ) async {
    createDocCalls.add(body);
    return ReportDocumentType(
      id: 'dt-new',
      code: body['code'] as String,
      name: body['name'] as String,
      status: 'ACTIVE',
      required: body['required'] as bool? ?? false,
      sortOrder: body['sortOrder'] as int? ?? 0,
    );
  }

  @override
  Future<ReportDocumentType> updateDocumentType(
    String id,
    Map<String, dynamic> body,
  ) async {
    updateDocCalls.add((id: id, body: body));
    return docTypes.first;
  }

  @override
  Future<ReportDocumentType> retireDocumentType(String id) async {
    retireDocCalls.add(id);
    return docTypes.first;
  }

  @override
  Future<List<ReportDocumentType>> reorderDocumentTypes(
    List<String> ids,
  ) async {
    reorderDocCalls.add(ids);
    return docTypes;
  }

  @override
  Future<ConfigHealth> configHealth() async {
    return health;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> _pumpW6Router(
  WidgetTester tester, {
  required Size size,
  required _RecordingW6Api api,
  required String initialLocation,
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
        path: '/reports/document-types',
        builder: (_, _) =>
            inShell('/reports/document-types', const DocumentTypesPage()),
      ),
      GoRoute(
        path: '/checklist/health',
        builder: (_, state) => inShell(
          '/checklist/items',
          ConfigHealthPage(
            initialEntity: state.uri.queryParameters['entity'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/checklist/items',
        builder: (_, _) => const Scaffold(body: Text('ITEMS_ROUTE')),
      ),
      GoRoute(
        path: '/checklist/option-sets',
        builder: (_, _) => const Scaffold(body: Text('OPTION_SETS_ROUTE')),
      ),
      GoRoute(
        path: '/checklist/templates',
        builder: (_, _) => const Scaffold(body: Text('TEMPLATES_ROUTE')),
      ),
      GoRoute(
        path: '/profile/languages',
        builder: (_, _) => const Scaffold(body: Text('LANGUAGES_ROUTE')),
      ),
      GoRoute(
        path: '/checklist/categories',
        builder: (_, _) => const Scaffold(body: Text('CATEGORIES_ROUTE')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: platformBaseOverrides(
        messages: w6TestMessages,
        extra: [
          platformConfigApiProvider.overrideWithValue(api),
          documentTypesProvider.overrideWith((_) => api.documentTypes()),
          configHealthProvider.overrideWith((_) => api.configHealth()),
        ],
      ),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(w6TestMessages),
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

void main() {
  testWidgets(
    'document types: add auto-code, edit keeps code, reorder, retire, activate',
    (tester) async {
      final api = _RecordingW6Api();
      await _pumpW6Router(
        tester,
        size: const Size(1440, 900),
        api: api,
        initialLocation: '/reports/document-types',
      );

      expect(
        find.byKey(const Key('document-type-row-VEHICLE_REGISTRATION')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('document-type-row-INSURANCE_CARD')),
        findsOneWidget,
      );

      // Add document type with auto-slugged code and required toggle
      await tester.tap(find.byKey(const Key('document-type-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('document-type-name')),
          matching: find.byType(TextField),
        ),
        'Emissions Certificate',
      );
      await tester.pumpAndSettle();
      expect(find.text('EMISSIONS_CERTIFICATE'), findsOneWidget);
      await tester.tap(find.byKey(const Key('document-type-required')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('document-type-editor-save')));
      await tester.pumpAndSettle();

      expect(api.createDocCalls.length, 1);
      expect(api.createDocCalls.first['code'], 'EMISSIONS_CERTIFICATE');
      expect(api.createDocCalls.first['required'], isTrue);

      // Edit keeps existing code
      await tester.tap(
        find.byKey(const Key('document-type-edit-VEHICLE_REGISTRATION')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('document-type-name')),
          matching: find.byType(TextField),
        ),
        'Vehicle Registration Card',
      );
      await tester.tap(find.byKey(const Key('document-type-editor-save')));
      await tester.pumpAndSettle();
      expect(api.updateDocCalls.length, 1);
      expect(api.updateDocCalls.first.body['code'], 'VEHICLE_REGISTRATION');

      // Reorder
      await tester.tap(
        find.byKey(const Key('document-type-down-VEHICLE_REGISTRATION')),
      );
      await tester.pumpAndSettle();
      expect(api.reorderDocCalls, [
        ['dt-2', 'dt-1'],
      ]);

      // Retire active
      await tester.tap(
        find.byKey(const Key('document-type-retire-VEHICLE_REGISTRATION')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('document-type-retire-confirm')));
      await tester.pumpAndSettle();
      expect(api.retireDocCalls, ['dt-1']);

      // Activate draft
      await tester.tap(
        find.byKey(const Key('document-type-activate-INSURANCE_CARD')),
      );
      await tester.pumpAndSettle();
      expect(api.updateDocCalls.last.id, 'dt-2');
      expect(api.updateDocCalls.last.body['active'], isTrue);
    },
  );

  testWidgets('document types: empty, error, phone floating primary', (
    tester,
  ) async {
    await _pumpW6Router(
      tester,
      size: const Size(1440, 900),
      api: _RecordingW6Api(
        docTypesError: const AppFailure(
          statusCode: 500,
          code: 'ERR',
          messageKey: 'error',
        ),
      ),
      initialLocation: '/reports/document-types',
    );
    expect(find.byKey(const Key('document-types-error')), findsOneWidget);

    await _pumpW6Router(
      tester,
      size: const Size(1440, 900),
      api: _RecordingW6Api(docTypes: const []),
      initialLocation: '/reports/document-types',
    );
    expect(find.byKey(const Key('document-types-empty')), findsOneWidget);

    await _pumpW6Router(
      tester,
      size: const Size(390, 844),
      api: _RecordingW6Api(),
      initialLocation: '/reports/document-types',
    );
    expect(find.byType(PtFloatingAction), findsOneWidget);
  });

  testWidgets(
    'config health: healthy, unhealthy groups, entity filter, refs +N, and Fix routes',
    (tester) async {
      expect(healthEntityRoute('ITEM'), '/checklist/items');
      expect(healthEntityRoute('OPTION_SET'), '/checklist/option-sets');
      expect(healthEntityRoute('TEMPLATE'), '/checklist/templates');
      expect(
        healthEntityRoute('LANGUAGE'),
        isNull,
        reason: 'the Languages module was removed (L5-01)',
      );
      expect(healthEntityRoute('DOCUMENT_TYPE'), '/reports/document-types');
      expect(healthEntityRoute('CATEGORY'), '/checklist/categories');
      expect(healthEntityRoute('UNKNOWN'), isNull);

      // Healthy state
      await _pumpW6Router(
        tester,
        size: const Size(1440, 900),
        api: _RecordingW6Api(health: w6HealthyFixture),
        initialLocation: '/checklist/health',
      );
      expect(
        find.byKey(const Key('config-health-all-healthy')),
        findsOneWidget,
      );

      // Unhealthy state
      final router = await _pumpW6Router(
        tester,
        size: const Size(1440, 900),
        api: _RecordingW6Api(),
        initialLocation: '/checklist/health',
      );
      expect(
        find.byKey(const Key('health-check-card-SAFETY_EVIDENCE')),
        findsOneWidget,
      );
      expect(find.text('+1'), findsOneWidget);
      expect(
        find.byKey(const Key('health-fix-SAFETY_EVIDENCE')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('health-fix-CUSTOM_UNKNOWN')), findsNothing);

      // Entity filter updates ?entity=
      await tester.tap(find.byKey(const Key('config-health-entity-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OPTION_SET').last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('health-check-card-RETIRED_OPTIONS')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('health-check-card-SAFETY_EVIDENCE')),
        findsNothing,
      );
      expect(
        router.routeInformationProvider.value.uri.queryParameters['entity'],
        'OPTION_SET',
      );

      // Fix routes to owning screen
      await tester.tap(find.byKey(const Key('health-fix-RETIRED_OPTIONS')));
      await tester.pumpAndSettle();
      expect(find.text('OPTION_SETS_ROUTE'), findsOneWidget);
    },
  );

  testWidgets('config health issue count is a live region and announces once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final api = _RecordingW6Api();
    await _pumpW6Router(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/health',
    );
    final probe = LiveRegionProbe(tester)..start();

    expectLiveRegion(
      tester,
      find.byKey(const Key('config-health-issue-count')),
      '3 issues',
    );

    api.health = ConfigHealth.fromJson(const <String, dynamic>{
      'healthy': false,
      'checks': <Map<String, dynamic>>[
        <String, dynamic>{
          'code': 'SAFETY_EVIDENCE',
          'severity': 'ERROR',
          'tone': 'danger',
          'entityType': 'ITEM',
          'messageEn': '2 safety items are missing photo evidence rules.',
          'messageAr': '2 safety items are missing photo evidence rules.',
          'affected': 2,
          'references': <String>[],
        },
      ],
    });
    ProviderScope.containerOf(tester.element(find.byType(ConfigHealthPage)))
        .invalidate(configHealthProvider);
    await tester.pumpAndSettle();

    expect(probe.take(), <String>['1 issue']);
    handle.dispose();
  });
}
