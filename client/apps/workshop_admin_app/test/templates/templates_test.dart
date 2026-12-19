import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/templates/template_builder_page.dart';
import 'package:workshop_admin_app/src/features/templates/template_version_view_page.dart';
import 'package:workshop_admin_app/src/features/templates/templates_tab.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> _messages = <String, String>{
  'commonBack': 'Back',
  'retryAction': 'Retry',
  'search': 'Search',
  'filterAll': 'All',
  'commonLoadFailed': 'Could not load.',
  'jobsClearFilters': 'Clear filters',
  'newTemplate': 'New template',
  'templatesEmptyTitle': 'No templates yet',
  'templateItemsCount': '{count} items',
  'tmplDuplicate': 'Clone',
  'readOnlyVersion': 'Read-only version',
  'noItems': 'No items',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'templatesTitle': 'Templates',
  'templatesCountSummary': '{workshop} workshop · {platform} platform',
  'templatesScopeWorkshop': 'Workshop',
  'templatesScopePlatform': 'Platform',
  'templatesNoResults': 'No templates match these filters',
  'templatesVersionTitle': 'Version {version}',
  'templatesVersionItems': '{categories} categories · {items} items',
  'status': 'Status',
  'templatesAllStatuses': 'All statuses',
  'templatesSource': 'Source',
  'templatesCategoryOne': '{count} category',
  'templatesCategoryMany': '{count} categories',
  'templatesItemOne': '{count} item',
  'templatesItemMany': '{count} items',
  'templatesSeverity': 'Severity',
  'templatesNote': 'Note',
  'templatesEvidence': 'Evidence',
  'templatesReasons': 'Reasons',
  'templatesEquipment': 'Equipment',
  'templatesRequirementRequired': 'Required',
  'templatesRequirementOptional': 'Optional',
  'templatesRequirementMinPhotos': 'Required min {count}',
  'tmplPublished': 'Published',
  'tmplDraft': 'Draft',
};

const List<ReferenceRecord> _templateStatuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PUBLISHED',
    labelKey: 'tmplPublished',
    tone: 'success',
    order: 1,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'DRAFT',
    labelKey: 'tmplDraft',
    tone: 'warning',
    order: 2,
    selectable: true,
  ),
];

const List<TemplateSummary> _templates = <TemplateSummary>[
  TemplateSummary(
    id: 'tpl-ws-1',
    code: 'PRE_PURCHASE',
    scope: TemplateScope.workshop,
    name: '50-Point Pre-Purchase',
    serviceType: 'PRE_PURCHASE',
    vehicleType: 'PASSENGER',
    status: 'PUBLISHED',
    currentVersion: 3,
    itemCount: 50,
    updatedAt: '2026-12-08T09:00:00Z',
  ),
  TemplateSummary(
    id: 'tpl-plat-1',
    code: 'ANNUAL_SAFETY',
    scope: TemplateScope.platform,
    name: 'Platform Annual Safety',
    serviceType: 'SAFETY_CHECK',
    vehicleType: 'SUV',
    status: 'DRAFT',
    currentVersion: 1,
    itemCount: 30,
    updatedAt: '2026-12-07T09:00:00Z',
  ),
];

const TemplateDetail _detail = TemplateDetail(
  id: 'tpl-ws-1',
  code: 'PRE_PURCHASE',
  scope: TemplateScope.workshop,
  name: '50-Point Pre-Purchase',
  description: 'Full inspection',
  serviceType: 'PRE_PURCHASE',
  vehicleType: 'PASSENGER',
  status: 'PUBLISHED',
  currentPublishedVersionId: 'ver-1',
  versions: <TemplateVersionSummary>[],
  draft: null,
);

const TemplateVersionView _versionView = TemplateVersionView(
  id: 'ver-1',
  versionNo: 3,
  status: 'PUBLISHED',
  publishedAt: '2026-12-08T09:00:00Z',
  categories: <TemplateCategoryView>[
    TemplateCategoryView(
      categoryId: 'cat-1',
      categoryCode: 'BRAKES',
      name: 'Brakes & Tires',
      sortOrder: 1,
      included: true,
    ),
  ],
  items: <TemplateItemView>[
    TemplateItemView(
      masterItemVersionId: 'miv-1',
      categoryId: 'cat-1',
      sortOrder: 1,
      stableCode: 'BRK-01',
      categoryLabel: 'Brakes & Tires',
      label: 'Front brake pads',
      instruction: 'Measure remaining pad thickness',
      versionNo: 2,
      resultOptions: <String>['PASS', 'ATTENTION', 'DEFECT'],
      severityPolicy: 'REQUIRED_ON_DEFECT',
      reasonCodes: <String>['WORN'],
      noteRequirement: 'OPTIONAL',
      evidenceRequirement: 'REQUIRED',
      minPhotos: 2,
      equipmentIds: <String>['eq-1'],
      guideImageId: null,
      sampleData: false,
    ),
  ],
);

List<Override> _templateOverrides({
  List<TemplateSummary>? templates,
  Future<List<TemplateSummary>> Function()? templatesBuilder,
  Future<TemplateVersionView> Function()? versionBuilder,
}) {
  return <Override>[
    ...workshopOverrides(),
    templatesProvider.overrideWith(
      (ref) => templatesBuilder != null
          ? templatesBuilder()
          : Future<List<TemplateSummary>>.value(templates ?? _templates),
    ),
    templateDetailProvider.overrideWith((ref, id) async => _detail),
    templateVersionProvider.overrideWith(
      (ref, key) => versionBuilder != null
          ? versionBuilder()
          : Future<TemplateVersionView>.value(_versionView),
    ),
    statusesProvider.overrideWith((ref, code) async {
      if (code == 'template') return _templateStatuses;
      return fixtureJobStatuses;
    }),
  ];
}

void main() {
  testWidgets('index filters, counts, URL state, no-results clear, and row push', (
    tester,
  ) async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: _templateOverrides(),
    );
    addTearDown(container.dispose);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = container.read(adminRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_messages),
          child: MaterialApp.router(
            theme: wsTheme(),
            routerConfig: router,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
          ),
        ),
      ),
    );

    router.go('/workshop/templates');
    await tester.pumpAndSettle();
    expect(find.byType(TemplatesTab), findsOneWidget);
    expect(find.text('Source'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    expect(find.textContaining('All statuses'), findsOneWidget);

    // Filter by PLATFORM -> updates URL ?scope=PLATFORM
    await tester.tap(find.byKey(const Key('templates-scope-PLATFORM')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.queryParameters['scope'],
      'PLATFORM',
    );
    expect(find.text('50-Point Pre-Purchase'), findsNothing);
    expect(find.text('Platform Annual Safety'), findsOneWidget);

    // Scope and status stay independent
    await tester.tap(find.byKey(const Key('templates-status-DRAFT')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.queryParameters['scope'],
      'PLATFORM',
    );
    expect(
      router.routeInformationProvider.value.uri.queryParameters['status'],
      'DRAFT',
    );
    await tester.tap(find.byKey(const Key('templates-status-all')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.queryParameters['scope'],
      'PLATFORM',
    );
    expect(
      router.routeInformationProvider.value.uri.queryParameters['status'],
      isNull,
    );

    // Search -> no results -> clear filters
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('templates-search')),
        matching: find.byType(TextField),
      ),
      'zzzzz',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('templates-no-results')), findsOneWidget);

    await tester.tap(find.byKey(const Key('templates-clear-filters')));
    await tester.pumpAndSettle();
    expect(find.text('50-Point Pre-Purchase'), findsOneWidget);

    // Tap row -> pushes TemplateBuilderPage
    await tester.tap(find.byKey(const Key('template-tpl-ws-1')));
    await tester.pumpAndSettle();
    expect(find.byType(TemplateBuilderPage), findsOneWidget);
  });

  testWidgets('clone action is offered for platform and organisation sources', (
    tester,
  ) async {
    const sources = <TemplateSummary>[
      TemplateSummary(
        id: 'tpl-ws-1',
        scope: TemplateScope.workshop,
        name: 'Own branch template',
        serviceType: 'FULL',
        vehicleType: 'CAR',
        status: 'PUBLISHED',
        currentVersion: 1,
        itemCount: 2,
      ),
      TemplateSummary(
        id: 'tpl-plat-1',
        scope: TemplateScope.platform,
        name: 'Global template',
        serviceType: 'FULL',
        vehicleType: 'CAR',
        status: 'PUBLISHED',
        currentVersion: 1,
        itemCount: 2,
      ),
      TemplateSummary(
        id: 'tpl-org-1',
        scope: TemplateScope.org,
        name: 'Org template',
        serviceType: 'FULL',
        vehicleType: 'CAR',
        status: 'PUBLISHED',
        currentVersion: 1,
        itemCount: 2,
      ),
    ];
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _templateOverrides(templates: sources),
      messages: _messages,
      child: const Scaffold(body: TemplatesTab()),
    );

    // TPL2-02: a branch admin clones global and organisation templates into
    // the branch; its own branch template is edited instead.
    expect(find.byKey(const Key('clone-template-tpl-plat-1')), findsOneWidget);
    expect(find.byKey(const Key('clone-template-tpl-org-1')), findsOneWidget);
    expect(find.byKey(const Key('clone-template-tpl-ws-1')), findsNothing);
  });
  testWidgets('index empty and error states', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _templateOverrides(templates: const []),
      messages: _messages,
      child: const Scaffold(body: TemplatesTab()),
    );
    expect(find.byKey(const Key('templates-empty')), findsOneWidget);
  });

  testWidgets('index error state', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _templateOverrides(
        templatesBuilder: () async => throw Exception('boom'),
      ),
      messages: _messages,
      child: const Scaffold(body: TemplatesTab()),
    );
    expect(find.byKey(const Key('templates-error')), findsOneWidget);
  });

  testWidgets('version view renders categories/items, EN/AR switch refetches, read-only', (
    tester,
  ) async {
    // L2-02: the EN/AR chips switch the bundled locale, which persists
    // via SharedPreferences; mock it so setLanguage completes.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    var versionFetches = 0;
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _templateOverrides(
        versionBuilder: () async {
          versionFetches++;
          return _versionView;
        },
      ),
      messages: _messages,
      child: const Scaffold(
        body: TemplateVersionPage(templateId: 'tpl-ws-1', versionId: 'ver-1'),
      ),
    );

    expect(find.byKey(const Key('template-version-summary')), findsOneWidget);
    expect(find.text('\u20661\u2069 category · \u20661\u2069 item'), findsOneWidget);
    expect(find.text('Brakes & Tires'), findsOneWidget);
    expect(find.text('Front brake pads'), findsOneWidget);
    expect(find.text('BRK-01'), findsOneWidget);
    expect(find.text('Pass'), findsOneWidget);
    expect(find.textContaining('REQUIRED'), findsNothing);
    expect(find.textContaining('OPTIONAL'), findsNothing);
    expect(find.textContaining('{}'), findsNothing);
    expect(find.text('2026-12-08T09:00:00Z'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(versionFetches, 1);

    // Switch to AR -> refetches templateVersionProvider
    await tester.tap(find.byKey(const Key('template-version-lang-ar')));
    await tester.pumpAndSettle();
    expect(versionFetches, 2);
  });

  testWidgets('version view renders 2 categories / 5 items and skips {} severity', (
    tester,
  ) async {
    final multi = TemplateVersionView(
      id: 'ver-2',
      versionNo: 4,
      status: 'PUBLISHED',
      publishedAt: '2026-12-08T09:00:00Z',
      categories: const <TemplateCategoryView>[
        TemplateCategoryView(
          categoryId: 'cat-1',
          categoryCode: 'BRAKES',
          name: 'Brakes',
          sortOrder: 1,
          included: true,
        ),
        TemplateCategoryView(
          categoryId: 'cat-2',
          categoryCode: 'ENGINE',
          name: 'Engine',
          sortOrder: 2,
          included: true,
        ),
      ],
      items: List<TemplateItemView>.generate(
        5,
        (i) => TemplateItemView(
          masterItemVersionId: 'miv-$i',
          categoryId: i < 2 ? 'cat-1' : 'cat-2',
          sortOrder: i,
          stableCode: 'ITM-0$i',
          categoryLabel: i < 2 ? 'Brakes' : 'Engine',
          label: 'Check item $i',
          instruction: 'Inspect $i',
          versionNo: 1,
          resultOptions: const <String>['PASS'],
          severityPolicy: '{}',
          reasonCodes: const <String>[],
          noteRequirement: 'NONE',
          evidenceRequirement: 'NONE',
          minPhotos: 0,
          equipmentIds: const <String>[],
          guideImageId: null,
          sampleData: false,
        ),
      ),
    );

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _templateOverrides(versionBuilder: () async => multi),
      messages: _messages,
      child: const Scaffold(
        body: TemplateVersionPage(templateId: 'tpl-ws-1', versionId: 'ver-2'),
      ),
    );

    expect(
      find.text('\u20662\u2069 categories · \u20665\u2069 items'),
      findsOneWidget,
    );
    expect(find.textContaining('Severity:'), findsNothing);
    expect(find.textContaining('{}'), findsNothing);
  });

  testWidgets('version view error state', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _templateOverrides(
        versionBuilder: () async => throw Exception('boom'),
      ),
      messages: _messages,
      child: const Scaffold(
        body: TemplateVersionPage(templateId: 'tpl-ws-1', versionId: 'ver-1'),
      ),
    );
    expect(find.byKey(const Key('template-version-error')), findsOneWidget);
  });
}
