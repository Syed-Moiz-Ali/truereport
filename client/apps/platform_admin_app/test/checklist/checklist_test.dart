import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/master_library/categories_screen.dart';
import 'package:platform_admin_app/src/features/master_library/master_library_screen.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> checklistTestMessages = <String, String>{
  ...platformShellMessages,
  'tab.checklist.items': 'Items',
  'tab.checklist.categories': 'Categories',
  'tab.checklist.optionSets': 'Option sets',
  'tab.checklist.templates': 'Templates',
  'page.health.title': 'Config health',
  'checklist.health.severityBadgeHealthy': 'Healthy',
  'checklistHealthIssuesOne': '{count} issue',
  'checklistHealthIssuesMany': '{count} issues',
  'checklistItemsCountOne': '{count} item',
  'checklistItemsCountMany': '{count} items',
  'checklistPublishedOne': '{count} published',
  'checklistPublishedMany': '{count} published',
  'checklistDraftOne': '{count} draft',
  'checklistDraftMany': '{count} drafts',
  'checklistCategoriesCountOne': '{count} category',
  'checklistCategoriesCountMany': '{count} categories',
  'checklistColItem': 'Item',
  'checklistColCategory': 'Category',
  'checklistColVersion': 'Version',
  'checklistColUnitTool': 'Unit / tool',
  'checklistColSafety': 'Safety',
  'workshopsColStatus': 'Status',
  'button.item.add': 'New item',
  'button.category.add': 'Add category',
  'button.clearFilters': 'Clear filters',
  'button.retry': 'Retry',
  'button.edit': 'Edit',
  'button.save': 'Save',
  'button.retire': 'Retire',
  'button.content.activate': 'Activate',
  'filter.all': 'All',
  'filter.search': 'Search items by code or label...',
  'filter.allCategories': 'All categories',
  'badge.safetyCritical': 'Safety critical',
  'checklist.items.emptyInitialTitle': 'No checklist items yet',
  'checklist.items.emptyInitialBody': 'Create your first inspection item.',
  'checklist.items.emptyFilteredTitle': 'No items match these filters',
  'checklist.items.emptyFilteredBody':
      'Try adjusting your search or clearing filters.',
  'checklist.categories.emptyTitle': 'No categories yet',
  'checklist.categories.emptyBody':
      'Categories organize inspection checkpoints.',
  'checklist.categories.itemCount': '{count} items',
  'checklist.categories.buttonViewItems': 'View items',
  'field.category.code': 'Category code',
  'field.category.nameEn': 'Category name',
  'field.category.order': 'Sort order',
  'dialog.category.retire.title': 'Retire category',
  'dialog.retire.confirm': 'Retire this category? Existing templates keep it.',
  'validation.requiredField': 'This field is required.',
  'statusDraft': 'Draft',
  'statusPublished': 'Published',
  'statusRetired': 'Retired',
  'statusActive': 'Active',
};

const List<PlatformCategory> w4aCategoriesFixture = <PlatformCategory>[
  PlatformCategory(
    id: 'cat-1',
    code: 'ENGINE',
    name: 'Engine & Drivetrain',
    status: 'PUBLISHED',
    sortOrder: 10,
    active: true,
    itemCount: 3,
    translations: <String, Map<String, String>>{
      'name': <String, String>{'ar': 'المحرك ونقل الحركة'},
    },
  ),
  PlatformCategory(
    id: 'cat-2',
    code: 'BRAKES',
    name: 'Brakes & Suspension',
    status: 'PUBLISHED',
    sortOrder: 20,
    active: true,
    itemCount: 2,
  ),
];

const List<PlatformItem> w4aItemsFixture = <PlatformItem>[
  PlatformItem(
    id: 'item-1',
    code: 'ENG_OIL_LEAK',
    label: 'Engine oil leak check',
    categoryId: 'cat-1',
    categoryLabelEn: 'Engine & Drivetrain',
    status: 'PUBLISHED',
    currentVersion: 3,
    sampleData: false,
    updatedAt: '2026-12-01T10:00:00Z',
    measurementUnit: 'bar',
    sensorTool: 'Pressure gauge',
    safetyCritical: true,
    multiPoint: false,
    maxTyreAgeYears: 0,
    allowFreeTextNote: true,
    sortOrder: 10,
    guideImageId: '',
  ),
  PlatformItem(
    id: 'item-2',
    code: 'BRK_PAD_DEPTH',
    label: 'Brake pad thickness',
    categoryId: 'cat-2',
    categoryLabelEn: 'Brakes & Suspension',
    status: 'DRAFT',
    currentVersion: 1,
    sampleData: false,
    updatedAt: '2026-12-02T10:00:00Z',
    measurementUnit: 'mm',
    sensorTool: 'Caliper',
    safetyCritical: false,
    multiPoint: false,
    maxTyreAgeYears: 0,
    allowFreeTextNote: false,
    sortOrder: 20,
    guideImageId: '',
  ),
];

const ConfigHealth w4aHealthIssuesFixture = ConfigHealth(
  healthy: false,
  checks: <HealthCheck>[
    HealthCheck(
      code: 'TRANSLATIONS',
      severity: 'WARN',
      messageEn: '2 missing translations',
      messageAr: '2 missing translations',
      affected: 2,
      references: <String>[],
    ),
  ],
);

class _RecordingConfigApi implements PlatformConfigApi {
  _RecordingConfigApi({
    this.itemsList = w4aItemsFixture,
    this.categoriesList = w4aCategoriesFixture,
    this.itemsError,
    this.categoriesError,
  });

  final List<PlatformItem> itemsList;
  final List<PlatformCategory> categoriesList;
  final Object? itemsError;
  final Object? categoriesError;

  final List<Map<String, dynamic>> createCategoryCalls = [];
  final List<({String id, Map<String, dynamic> body})> updateCategoryCalls = [];
  final List<String> retireCategoryCalls = [];
  final List<String> duplicateCalls = [];

  @override
  Future<List<PlatformCategory>> categories() async {
    if (categoriesError != null) throw categoriesError!;
    return categoriesList;
  }

  @override
  Future<List<PlatformItem>> items({
    String search = '',
    String categoryId = '',
    String status = '',
  }) async {
    if (itemsError != null) throw itemsError!;
    return itemsList
        .where((item) {
          if (categoryId.isNotEmpty && item.categoryId != categoryId) {
            return false;
          }
          if (status.isNotEmpty && item.status.toUpperCase() != status) {
            return false;
          }
          if (search.isNotEmpty) {
            final q = search.toLowerCase();
            return item.label.toLowerCase().contains(q) ||
                item.code.toLowerCase().contains(q);
          }
          return true;
        })
        .toList(growable: false);
  }

  @override
  Future<ConfigHealth> configHealth() async => w4aHealthIssuesFixture;

  @override
  Future<PlatformCategory> createCategory(Map<String, dynamic> body) async {
    createCategoryCalls.add(body);
    return PlatformCategory(
      id: 'cat-new',
      code: body['code'] as String,
      name: body['name'] as String,
      status: 'PUBLISHED',
      sortOrder: body['sortOrder'] as int,
      active: true,
      itemCount: 0,
    );
  }

  @override
  Future<PlatformCategory> updateCategory(
    String id,
    Map<String, dynamic> body,
  ) async {
    updateCategoryCalls.add((id: id, body: body));
    return PlatformCategory(
      id: id,
      code: body['code'] as String,
      name: body['name'] as String,
      status: 'PUBLISHED',
      sortOrder: body['sortOrder'] as int,
      active: true,
      itemCount: 3,
    );
  }

  @override
  Future<PlatformCategory> retireCategory(String id) async {
    retireCategoryCalls.add(id);
    return w4aCategoriesFixture.first;
  }

  @override
  Future<PlatformItemDetail> duplicateItem(String itemId) async {
    duplicateCalls.add(itemId);
    return PlatformItemDetail.fromJson(const <String, dynamic>{
      'item': <String, dynamic>{
        'id': 'item-copy',
        'stableCode': 'ENG_OIL_LEAK_COPY',
        'categoryId': 'cat-1',
        'label': 'Engine oil leak check (copy)',
        'status': 'DRAFT',
      },
      'versions': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'iv-copy',
          'versionNo': 1,
          'status': 'DRAFT',
          'label': 'Engine oil leak check (copy)',
        },
      ],
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> _pumpChecklistRouter(
  WidgetTester tester, {
  required Size size,
  required String initialLocation,
  required _RecordingConfigApi api,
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
        path: '/checklist/items',
        builder: (context, state) => inShell(
          '/checklist/items',
          MasterLibraryScreen(
            initialQuery: state.uri.queryParameters['q'] ?? '',
            initialCategory: state.uri.queryParameters['category'] ?? '',
            initialStatus: state.uri.queryParameters['status'] ?? '',
          ),
        ),
        routes: [
          GoRoute(
            path: 'new',
            builder: (_, _) => const Scaffold(body: Text('ITEM_NEW')),
          ),
          GoRoute(
            path: ':id/edit',
            builder: (_, state) =>
                Scaffold(body: Text('ITEM_EDIT:${state.pathParameters['id']}')),
          ),
        ],
      ),
      GoRoute(
        path: '/checklist/categories',
        builder: (_, _) =>
            inShell('/checklist/categories', const CategoriesScreen()),
      ),
      GoRoute(
        path: '/checklist/health',
        builder: (_, _) => const Scaffold(body: Text('CONFIG_HEALTH')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: platformBaseOverrides(
        messages: checklistTestMessages,
        extra: [platformConfigApiProvider.overrideWithValue(api)],
      ),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(checklistTestMessages),
        child: MaterialApp.router(
          theme: platformTheme(),
          locale: const Locale('en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets(
    'items index syncs URL filters, shows counts, and routes to editor',
    (tester) async {
      final api = _RecordingConfigApi();
      final router = await _pumpChecklistRouter(
        tester,
        size: const Size(1440, 900),
        initialLocation: '/checklist/items',
        api: api,
      );

      expect(find.text('2 items · 1 published · 1 draft'), findsOneWidget);
      expect(find.byKey(const Key('checklist-items-table')), findsOneWidget);
      expect(find.text('Engine oil leak check'), findsOneWidget);
      expect(find.text('Brake pad thickness'), findsOneWidget);
      expect(find.text('Config health · 1 issue'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('checklist-items-status-PUBLISHED')),
      );
      await tester.pumpAndSettle();
      expect(
        GoRouterState.of(tester.element(find.byType(MasterLibraryScreen)))
            .uri
            .queryParameters['status'],
        'PUBLISHED',
      );
      expect(find.text('Engine oil leak check'), findsOneWidget);
      expect(find.text('Brake pad thickness'), findsNothing);

      await tester.tap(find.byKey(const Key('checklist-item-row-item-1')));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        '/checklist/items/item-1/edit',
      );
    },
  );

  testWidgets('duplicate row action opens the new draft item', (tester) async {
    final api = _RecordingConfigApi();
    final router = await _pumpChecklistRouter(
      tester,
      size: const Size(1440, 900),
      initialLocation: '/checklist/items',
      api: api,
    );

    await tester.tap(find.byKey(const Key('checklist-item-duplicate-item-1')));
    await tester.pumpAndSettle();

    expect(api.duplicateCalls, <String>['item-1']);
    expect(
      router.routeInformationProvider.value.uri.path,
      '/checklist/items/item-copy/edit',
    );
  });

  testWidgets(
    'items 390 has zero overflow and empty/no-results/error states work',
    (tester) async {
      final api = _RecordingConfigApi();
      await _pumpChecklistRouter(
        tester,
        size: const Size(390, 844),
        initialLocation: '/checklist/items',
        api: api,
      );
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('checklist-items-phone-list')),
        findsOneWidget,
      );
      final rowRect = tester.getRect(
        find.byKey(const Key('checklist-item-row-item-1')),
      );
      expect(rowRect.right, lessThanOrEqualTo(390.0));

      // No results + Clear filters
      await _pumpChecklistRouter(
        tester,
        size: const Size(1440, 900),
        initialLocation: '/checklist/items?q=nonexistent',
        api: api,
      );
      expect(
        find.byKey(const Key('checklist-items-no-results')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('checklist-items-clear-filters-btn')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Engine oil leak check'), findsOneWidget);

      // Error state
      await _pumpChecklistRouter(
        tester,
        size: const Size(1440, 900),
        initialLocation: '/checklist/items',
        api: _RecordingConfigApi(itemsError: StateError('net')),
      );
      expect(find.byKey(const Key('checklist-items-error')), findsOneWidget);

      // Empty state
      await _pumpChecklistRouter(
        tester,
        size: const Size(1440, 900),
        initialLocation: '/checklist/items',
        api: _RecordingConfigApi(itemsList: const <PlatformItem>[]),
      );
      expect(find.byKey(const Key('checklist-items-empty')), findsOneWidget);
    },
  );

  testWidgets(
    'category draft revision pre-fills the editor and activates from the row',
    (tester) async {
      const draft = PlatformCategoryDraft(
        id: 'ver-1',
        name: 'Engine Systems (draft)',
        sortOrder: 11,
        translations: <String, Map<String, String>>{
          'name': <String, String>{'ar': 'Ù…Ø³ÙˆØ¯Ø©'},
        },
      );
      const category = PlatformCategory(
        id: 'cat-9',
        code: 'ENGINE',
        name: 'Engine & Drivetrain',
        status: 'ACTIVE',
        sortOrder: 10,
        active: true,
        itemCount: 0,
        draft: draft,
      );
      final api = _RecordingConfigApi(
        categoriesList: const <PlatformCategory>[category],
      );
      await _pumpChecklistRouter(
        tester,
        size: const Size(1440, 900),
        initialLocation: '/checklist/categories',
        api: api,
      );

      // The pending revision is visible on the row.
      expect(find.text('Draft'), findsOneWidget);

      // Editing opens the draft, not the ACTIVE values.
      await tester.tap(find.byKey(const Key('category-edit-cat-9')));
      await tester.pumpAndSettle();
      final nameField = find.descendant(
        of: find.byKey(const Key('category-field-name')),
        matching: find.byType(TextField),
      );
      expect(
        tester.widget<TextField>(nameField).controller!.text,
        'Engine Systems (draft)',
      );
      await tester.tap(find.byKey(const Key('category-sheet-cancel')));
      await tester.pumpAndSettle();

      // With a draft pending, the row action activates it (same PUT contract).
      await tester.tap(find.byKey(const Key('category-retire-cat-9')));
      await tester.pumpAndSettle();
      expect(
        api.updateCategoryCalls.single.body['name'],
        'Engine Systems (draft)',
      );
    },
  );
  testWidgets('categories list, add, edit, and retire call expected APIs', (
    tester,
  ) async {
    final api = _RecordingConfigApi();
    await _pumpChecklistRouter(
      tester,
      size: const Size(1440, 900),
      initialLocation: '/checklist/categories',
      api: api,
    );

    expect(find.text('2 categories · 5 items'), findsOneWidget);
    expect(find.text('Engine & Drivetrain'), findsOneWidget);
    expect(find.text('3 items'), findsOneWidget);

    // Add category
    await tester.tap(find.byKey(const Key('categories-add-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('category-form-sheet')), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('category-field-code')),
        matching: find.byType(TextField),
      ),
      'TIRES',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('category-field-name')),
        matching: find.byType(TextField),
      ),
      'Tires & Wheels',
    );
    await tester.pumpAndSettle();

    // L3-01: the sheet carries per-language tabs; the ar tab is a create-mode
    // field, and its text travels in the create payload.
    expect(find.byKey(const Key('category-translation-tabs')), findsOneWidget);
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('inline-translation-input-ar-name')),
        matching: find.byType(TextField),
      ),
      'إطارات وعجلات',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('category-sheet-save')));
    await tester.pumpAndSettle();
    expect(api.createCategoryCalls.length, 1);
    expect(api.createCategoryCalls.first['code'], 'TIRES');
    expect(
      ((api.createCategoryCalls.first['translations'] as Map)['name']
          as Map)['ar'],
      'إطارات وعجلات',
    );

    // Edit category
    await tester.tap(find.byKey(const Key('category-edit-cat-1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('category-field-name')),
        matching: find.byType(TextField),
      ),
      'Engine Systems',
    );
    await tester.tap(find.byKey(const Key('category-sheet-save')));
    await tester.pumpAndSettle();
    expect(api.updateCategoryCalls.length, 1);
    expect(api.updateCategoryCalls.first.id, 'cat-1');
    expect(api.updateCategoryCalls.first.body['name'], 'Engine Systems');

    // Retire category
    await tester.tap(find.byKey(const Key('category-retire-cat-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('category-retire-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('category-retire-confirm')));
    await tester.pumpAndSettle();
    expect(api.retireCategoryCalls, ['cat-1']);

    // Empty and error states
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: checklistTestMessages,
        extra: [
          platformConfigApiProvider.overrideWithValue(
            _RecordingConfigApi(categoriesList: const <PlatformCategory>[]),
          ),
        ],
      ),
      messages: checklistTestMessages,
      child: const CategoriesScreen(),
    );
    expect(find.byKey(const Key('categories-empty')), findsOneWidget);

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: checklistTestMessages,
        extra: [
          platformConfigApiProvider.overrideWithValue(
            _RecordingConfigApi(categoriesError: StateError('net')),
          ),
        ],
      ),
      messages: checklistTestMessages,
      child: const CategoriesScreen(),
    );
    expect(find.byKey(const Key('categories-error')), findsOneWidget);
  });

  testWidgets(
    'ChecklistTabBar shows all four labels without overflow at 390, 1024, and 1440',
    (tester) async {
      final api = _RecordingConfigApi();
      for (final size in const <Size>[
        Size(390, 844),
        Size(1024, 768),
        Size(1440, 900),
      ]) {
        await _pumpChecklistRouter(
          tester,
          size: size,
          initialLocation: '/checklist/items',
          api: api,
        );
        expect(tester.takeException(), isNull);
        for (final label in const [
          'Items',
          'Categories',
          'Option sets',
          'Templates',
        ]) {
          expect(
            find.descendant(
              of: find.byKey(const Key('checklist-tab-strip')),
              matching: find.text(label),
            ),
            findsOneWidget,
          );
        }
      }
    },
  );

  testWidgets(
    'floating primary renders above dock at 390 and inline at 1024/1440',
    (tester) async {
      final api = _RecordingConfigApi();
      await _pumpChecklistRouter(
        tester,
        size: const Size(390, 844),
        initialLocation: '/checklist/items',
        api: api,
      );
      final fabFinder = find.byType(PtFloatingAction);
      final dockFinder = find.byKey(const Key('pt-shell-dock'));
      expect(fabFinder, findsOneWidget);
      expect(dockFinder, findsOneWidget);
      expect(
        tester.getRect(fabFinder).bottom,
        lessThanOrEqualTo(tester.getRect(dockFinder).top),
      );
      expect(
        find.descendant(
          of: find.byType(SingleChildScrollView).first,
          matching: find.byKey(const Key('checklist-items-new-btn')),
        ),
        findsNothing,
      );

      for (final size in const <Size>[Size(1024, 768), Size(1440, 900)]) {
        await _pumpChecklistRouter(
          tester,
          size: size,
          initialLocation: '/checklist/items',
          api: api,
        );
        expect(find.byType(PtFloatingAction), findsNothing);
        expect(
          find.byKey(const Key('checklist-items-new-btn')),
          findsOneWidget,
        );
      }
    },
  );
}
