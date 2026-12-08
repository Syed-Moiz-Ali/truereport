import 'package:core/core.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/templates/template_builder_page.dart';
import 'package:workshop_admin_app/src/features/templates/template_version_view_page.dart';
import 'package:workshop_admin_app/src/features/templates/templates_tab.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

import '../support/overrides.dart';

const Map<String, String> _en = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'templatesTitle': 'Templates',
  'templatesCountSummary': '{workshop} workshop · {platform} platform',
  'templatesScopeWorkshop': 'Workshop',
  'templatesScopePlatform': 'Platform',
  'templatesNoResults': 'No templates match these filters',
  'templatesVersionTitle': 'Version {version}',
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
  'templateBuilderNew': 'New template',
  'templateBuilder': 'Template Builder',
  'templateBuilderSaveDraft': 'Save draft',
  'templateBuilderCreate': 'Create template',
  'templateBuilderCategories': 'Categories',
  'templateBuilderChecklist': 'Checklist',
  'templateBuilderSelected': 'Selected',
  'templateBuilderNoItems': 'No items selected',
  'templateBuilderReadOnly': 'Platform template — clone to edit',
  'templateBuilderVersions': 'Versions',
  'templateBuilderPublishConfirm': 'Publish this template?',
  'templatesResultOne': '{count} result',
  'templatesResultMany': '{count} results',
  'templatesVersionCurrent': 'Current',
  'templatesSelectedOf': 'Selected {selected} of {total}',
  'templateName': 'Template name',
  'templateDescription': 'Description',
  'serviceType': 'Service type',
  'vehicleType': 'Vehicle type',
  'searchItems': 'Search items',
  'publishTemplate': 'Publish',
  'published': 'Published',
  'templatePublished': 'Template published',
  'tmplDuplicate': 'Clone',
  'retire': 'Retire',
  'confirm': 'Are you sure?',
  'cancel': 'Cancel',
  'preview': 'Preview',
  'createDraft': 'Create draft',
  'readOnlyVersion': 'Read-only version',
  'requiredField': 'Required',
  'contentSaved': 'Saved',
  'commonBack': 'Back',
  'moveUp': 'Move up',
  'moveDown': 'Move down',
  'remove': 'Remove',
  'noItems': 'No items',
  'noResults': 'No results',
  'technicianClear': 'Clear',
  'translationReviewRequiredTitle': 'Translation review required',
  'translationReviewRequiredBody': 'Missing translations',
  'close': 'Close',
  'dashAgoMinutes': '{count}m ago',
  'dashAgoHours': '{count}h ago',
  'dashAgoDays': '{count}d ago',
  'templateItemsCount': '{count} items',
  'templatesAllStatuses': 'All statuses',
  'templatesSource': 'Source',
  'search': 'Search',
  'allStatuses': 'All',
  'newTemplate': 'New template',
};

PublishedItem _pubItem(
  String id,
  String code,
  String catId,
  String catName,
  String label,
) =>
    PublishedItem(
      itemId: 'item-$id',
      versionId: id,
      stableCode: code,
      categoryId: catId,
      categoryLabelEn: catName,
      categoryLabelAr: '',
      labelEn: label,
      labelAr: '',
      sampleData: false,
      version: ItemVersion.fromJson(<String, dynamic>{
        'id': id,
        'versionNo': 1,
        'status': 'PUBLISHED',
        'resultOptions': <String>['PASS', 'ATTENTION'],
        'noteRequirement': 'OPTIONAL',
        'evidenceRequirement': 'PHOTO',
        'minPhotos': 1,
        'translations': <String, dynamic>{
          'label': <String, dynamic>{'en': label},
        },
      }),
    );

class _FakeBuilderApi implements AdminApi {
  _FakeBuilderApi({
    this.initialDetail,
    this.failTranslationOnPublish = false,
  });

  TemplateDetail? initialDetail;
  bool failTranslationOnPublish;
  int createCalls = 0;
  int saveCalls = 0;
  int publishCalls = 0;
  int cloneCalls = 0;
  int retireCalls = 0;
  List<TemplateCategoryDraft> lastCategories = const [];
  List<TemplateItemDraft> lastItems = const [];

  @override
  Future<TemplateDetail> createTemplate({
    required String name,
    String? description,
    required String serviceType,
    String? vehicleType,
  }) async {
    createCalls++;
    initialDetail = TemplateDetail(
      id: 'tpl-created-1',
      code: 'WS-NEW',
      scope: TemplateScope.workshop,
      name: name,
      description: description,
      serviceType: serviceType,
      vehicleType: vehicleType,
      status: 'DRAFT',
      currentPublishedVersionId: null,
      versions: const [],
      draft: null,
    );
    return initialDetail!;
  }

  @override
  Future<TemplateDetail> saveTemplateDraft({
    required String id,
    required String name,
    String? description,
    required String serviceType,
    String? vehicleType,
    List<TemplateCategoryDraft>? categories,
    required List<TemplateItemDraft> items,
  }) async {
    saveCalls++;
    lastCategories = categories ?? const [];
    lastItems = items;
    initialDetail = TemplateDetail(
      id: id,
      code: 'WS-NEW',
      scope: TemplateScope.workshop,
      name: name,
      description: description,
      serviceType: serviceType,
      vehicleType: vehicleType,
      status: 'DRAFT',
      currentPublishedVersionId: null,
      versions: const [],
      draft: const TemplateVersionView(
        id: 'ver-1',
        versionNo: 1,
        status: 'DRAFT',
        publishedAt: '',
        categories: <TemplateCategoryView>[],
        items: <TemplateItemView>[],
      ),
    );
    return initialDetail!;
  }

  @override
  Future<TemplateDetail> publishTemplate(String id) async {
    publishCalls++;
    if (failTranslationOnPublish) {
      throw const AppFailure(
        code: 'TRANSLATION_REVIEW_REQUIRED',
        messageKey: 'translationReviewRequiredTitle',
        statusCode: 409,
        detail: '{"issues":[{"entityType":"ITEM","entityId":"iv-1","field":"label","lang":"ar","reason":"Missing Arabic translation"}]}',
      );
    }
    initialDetail = TemplateDetail(
      id: id,
      code: 'WS-NEW',
      scope: TemplateScope.workshop,
      name: initialDetail?.name ?? 'Published',
      description: initialDetail?.description,
      serviceType: initialDetail?.serviceType ?? 'FULL',
      vehicleType: initialDetail?.vehicleType,
      status: 'PUBLISHED',
      currentPublishedVersionId: 'ver-1',
      versions: const [
        TemplateVersionSummary(
          id: 'ver-1',
          versionNo: 1,
          status: 'PUBLISHED',
          publishedAt: '2026-12-08T10:00:00Z',
          itemCount: 1,
        ),
      ],
      draft: null,
    );
    return initialDetail!;
  }

  @override
  Future<TemplateDetail> cloneTemplate(String id) async {
    cloneCalls++;
    return const TemplateDetail(
      id: 'tpl-cloned-1',
      code: 'WS-CLONE',
      scope: TemplateScope.workshop,
      name: 'Cloned Template',
      description: null,
      serviceType: 'FULL',
      vehicleType: 'CAR',
      status: 'DRAFT',
      currentPublishedVersionId: null,
      versions: [],
      draft: TemplateVersionView(
        id: 'ver-c1',
        versionNo: 1,
        status: 'DRAFT',
        publishedAt: '',
        categories: <TemplateCategoryView>[],
        items: <TemplateItemView>[],
      ),
    );
  }

  @override
  Future<TemplateDetail> retireTemplate(String id) async {
    retireCalls++;
    initialDetail = TemplateDetail(
      id: id,
      code: 'WS-1',
      scope: TemplateScope.workshop,
      name: initialDetail?.name ?? 'Retired',
      description: null,
      serviceType: 'FULL',
      vehicleType: 'CAR',
      status: 'RETIRED',
      currentPublishedVersionId: null,
      versions: const [],
      draft: null,
    );
    return initialDetail!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

final _categories = <Category>[
  const Category(
    id: 'cat-eng',
    slug: 'ENGINE',
    status: 'ACTIVE',
    sortOrder: 0,
    labelEn: 'Engine',
    labelAr: '',
    itemCount: 2,
  ),
  const Category(
    id: 'cat-brk',
    slug: 'BRAKES',
    status: 'ACTIVE',
    sortOrder: 1,
    labelEn: 'Brakes',
    labelAr: '',
    itemCount: 1,
  ),
];

final _catalog = <PublishedItem>[
  _pubItem('iv-1', 'ENG-01', 'cat-eng', 'Engine', 'Engine Oil Level'),
  _pubItem('iv-2', 'ENG-02', 'cat-eng', 'Engine', 'Coolant Level'),
  _pubItem('iv-3', 'BRK-01', 'cat-brk', 'Brakes', 'Front Brake Pads'),
];

List<Override> _baseOverrides(
  _FakeBuilderApi api, {
  List<TemplateSummary> list = const [],
  TemplateVersionView? versionView,
}) =>
    [
      ...workshopOverrides(),
      adminApiProvider.overrideWithValue(api),
      templatesProvider.overrideWith((ref) async => list),
      templateDetailProvider.overrideWith((ref, id) async => api.initialDetail!),
      templateVersionProvider.overrideWith(
        (ref, key) async =>
            versionView ??
            const TemplateVersionView(
              id: 'ver-1',
              versionNo: 1,
              status: 'PUBLISHED',
              publishedAt: '2026-12-08T10:00:00Z',
              categories: [],
              items: [],
            ),
      ),
      workshopCategoriesProvider.overrideWith((ref) async => _categories),
      publishedItemsProvider.overrideWith((ref, key) async => _catalog),
      statusesProvider.overrideWith((ref, code) async => fixtureJobStatuses),
      reasonsProvider.overrideWith((ref) async => const <Reason>[]),
    ];

Future<void> _pumpApp(
  WidgetTester tester, {
  required Widget child,
  required List<Override> overrides,
  Size size = const Size(1280, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_en),
        child: MaterialApp(
          theme: wsTheme(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'metadata validation, category select-all/clear, item toggle & reorder, save draft payload',
    (tester) async {
      final api = _FakeBuilderApi();
      await _pumpApp(
        tester,
        overrides: _baseOverrides(api),
        child: const TemplateBuilderPage(),
      );

      // Categories header reads Selected 0 of 2 initially; item meta has "results".
      expect(find.text('Selected \u20660\u2069 of \u20662\u2069'), findsOneWidget);
      expect(find.textContaining('2\u2069 results · Evidence:'), findsAtLeastNWidgets(1));
      expect(find.textContaining('2 · Evidence:'), findsNothing);

      // Submit with empty name -> shows Required, does not call API.
      await tester.tap(find.byKey(const Key('builder-primary')));
      await tester.pumpAndSettle();
      expect(find.text('Required'), findsOneWidget);
      expect(api.createCalls, 0);

      // Select-all on Engine adds both Engine items.
      await tester.tap(find.byKey(const Key('builder-items-select-all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('builder-selected-remove-iv-1')), findsOneWidget);
      expect(find.byKey(const Key('builder-selected-remove-iv-2')), findsOneWidget);

      // Reorder iv-2 up before iv-1.
      await tester.tap(find.byKey(const Key('builder-selected-up-iv-2')));
      await tester.pumpAndSettle();

      // Clear Engine, then toggle Brakes item via category switch.
      await tester.tap(find.byKey(const Key('builder-items-clear')));
      await tester.pumpAndSettle();
      expect(find.text('No items selected'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('builder-category-cat-brk')),
      );
      await tester.tap(find.byKey(const Key('builder-category-cat-brk')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('builder-item-iv-3')));
      await tester.tap(find.byKey(const Key('builder-item-iv-3')));
      await tester.pumpAndSettle();

      // Reorder Brakes category up before Engine.
      await tester.tap(find.byKey(const Key('builder-cat-up-cat-brk')));
      await tester.pumpAndSettle();

      // Fill name and save draft -> verify payload categories included flags & item order.
      await tester.enterText(
        find.byKey(const Key('template-builder-name')),
        'Brakes Special',
      );
      await tester.tap(find.byKey(const Key('builder-primary')));
      await tester.pumpAndSettle();

      expect(api.createCalls, 1);
      expect(api.saveCalls, 1);
      expect(api.lastCategories.length, 2);
      expect(api.lastCategories[0].categoryId, 'cat-brk');
      expect(api.lastCategories[0].included, isTrue);
      expect(api.lastCategories[0].sortOrder, 0);
      expect(api.lastCategories[1].categoryId, 'cat-eng');
      expect(api.lastCategories[1].included, isFalse);
      expect(api.lastCategories[1].sortOrder, 1);
      expect(api.lastItems.map((e) => e.masterItemVersionId), ['iv-3']);
    },
  );

  testWidgets('publish gate: disabled when empty, translation dialog on 409', (
    tester,
  ) async {
    final api = _FakeBuilderApi(failTranslationOnPublish: true);
    await _pumpApp(
      tester,
      overrides: _baseOverrides(api),
      child: const TemplateBuilderPage(),
    );

    // Overflow -> Publish is disabled when no items selected.
    await tester.tap(find.byKey(const Key('builder-overflow')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();
    expect(find.text('Publish this template?'), findsNothing);
    // Dismiss the open overflow menu before interacting with the page.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Select an item, fill name, publish -> shows translation issues dialog.
    await tester.ensureVisible(find.byKey(const Key('builder-item-iv-1')));
    await tester.tap(find.byKey(const Key('builder-item-iv-1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('template-builder-name')),
      'Engine Check',
    );
    await tester.tap(find.byKey(const Key('builder-overflow')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();
    expect(find.text('Publish this template?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('builder-publish-confirm-btn')));
    await tester.pumpAndSettle();

    expect(api.publishCalls, 1);
    expect(find.text('Translation review required'), findsOneWidget);
  });

  testWidgets('platform template is read-only with Clone action', (
    tester,
  ) async {
    const platformTemplate = TemplateDetail(
      id: 'tpl-plat',
      code: 'STD-1',
      scope: TemplateScope.platform,
      name: 'Platform Standard',
      description: 'Locked',
      serviceType: 'FULL',
      vehicleType: 'CAR',
      status: 'PUBLISHED',
      currentPublishedVersionId: 'ver-1',
      versions: [],
      draft: null,
    );
    final api = _FakeBuilderApi(initialDetail: platformTemplate);
    await _pumpApp(
      tester,
      overrides: _baseOverrides(api),
      child: const TemplateBuilderPage(templateId: 'tpl-plat'),
    );

    expect(
      find.byKey(const Key('template-builder-platform-banner')),
      findsOneWidget,
    );
    expect(find.text('Platform template — clone to edit'), findsOneWidget);
    expect(find.byKey(const Key('builder-primary')), findsNothing);

    await tester.tap(find.text('Clone'));
    await tester.pumpAndSettle();
    expect(api.cloneCalls, 1);
  });

  testWidgets('retire confirm sheet calls retireTemplate', (tester) async {
    const detail = TemplateDetail(
      id: 'tpl-1',
      code: 'WS-1',
      scope: TemplateScope.workshop,
      name: 'Workshop Check',
      description: null,
      serviceType: 'FULL',
      vehicleType: 'CAR',
      status: 'DRAFT',
      currentPublishedVersionId: null,
      versions: [
        TemplateVersionSummary(
          id: 'ver-0',
          versionNo: 1,
          status: 'PUBLISHED',
          publishedAt: '2026-12-08T10:00:00Z',
          itemCount: 1,
        ),
      ],
      draft: TemplateVersionView(
        id: 'ver-1',
        versionNo: 2,
        status: 'DRAFT',
        publishedAt: '',
        categories: [],
        items: [],
      ),
    );
    final api = _FakeBuilderApi(initialDetail: detail);
    await _pumpApp(
      tester,
      overrides: _baseOverrides(api),
      child: const TemplateBuilderPage(templateId: 'tpl-1'),
    );

    await tester.tap(find.byKey(const Key('builder-overflow')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retire'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('builder-retire-confirm-btn')));
    await tester.pumpAndSettle();
    expect(api.retireCalls, 1);
  });

  testWidgets(
    'GoRouter: index -> builder -> version -> back, plus cold load /new & /:id/edit',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const detail = TemplateDetail(
        id: 'tpl-1',
        code: 'WS-1',
        scope: TemplateScope.workshop,
        name: '50-Point Pre-Purchase',
        description: null,
        serviceType: 'PRE_PURCHASE',
        vehicleType: 'CAR',
        status: 'PUBLISHED',
        currentPublishedVersionId: 'ver-1',
        versions: [
          TemplateVersionSummary(
            id: 'ver-1',
            versionNo: 1,
            status: 'PUBLISHED',
            publishedAt: '2026-12-08T10:00:00Z',
            itemCount: 1,
          ),
        ],
        draft: TemplateVersionView(
          id: 'ver-2',
          versionNo: 2,
          status: 'DRAFT',
          publishedAt: '',
          categories: [],
          items: [],
        ),
      );
      final api = _FakeBuilderApi(initialDetail: detail);
      final summaries = [
        const TemplateSummary(
          id: 'tpl-1',
          code: 'WS-1',
          scope: TemplateScope.workshop,
          name: '50-Point Pre-Purchase',
          serviceType: 'PRE_PURCHASE',
          vehicleType: 'CAR',
          status: 'PUBLISHED',
          currentVersion: 1,
          itemCount: 1,
          updatedAt: '2026-12-08T10:00:00Z',
        ),
      ];

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: _baseOverrides(api, list: summaries),
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              final router = ref.watch(adminRouterProvider);
              return UiStringsScope(
                strings: UiStrings.fromMessages(_en),
                child: MaterialApp.router(
                  routerConfig: router,
                  theme: wsTheme(),
                  localizationsDelegates: const [
                    GlobalMaterialLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final router = container.read(adminRouterProvider);
      router.go('/workshop/templates');
      await tester.pumpAndSettle();
      expect(find.byType(TemplatesTab), findsOneWidget);

      // Tap row -> builder
      await tester.tap(find.byKey(const Key('template-tpl-1')));
      await tester.pumpAndSettle();
      expect(find.byType(TemplateBuilderPage), findsOneWidget);

      // Versions row shows Current once, Published once, and yMMMd date (not numeric-only).
      final versionRow = find.byKey(const Key('builder-version-ver-1'));
      expect(
        find.descendant(of: versionRow, matching: find.text('Current')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: versionRow, matching: find.text('Published')),
        findsOneWidget,
      );
      expect(find.textContaining('Dec 8, 2026'), findsOneWidget);
      expect(find.textContaining('12/8/2026'), findsNothing);

      // Tap version -> version view -> back returns to builder
      await tester.ensureVisible(find.byKey(const Key('builder-version-ver-1')));
      await tester.tap(find.byKey(const Key('builder-version-ver-1')));
      await tester.pumpAndSettle();
      expect(find.byType(TemplateVersionPage), findsOneWidget);

      await tester.tap(find.byKey(const Key('template-version-back')));
      await tester.pumpAndSettle();
      expect(find.byType(TemplateBuilderPage), findsOneWidget);

      // Cold load /new and /:id/edit
      router.go('/workshop/templates/new');
      await tester.pumpAndSettle();
      expect(find.text('New template'), findsOneWidget);

      router.go('/workshop/templates/tpl-1/edit');
      await tester.pumpAndSettle();
      expect(find.text('50-Point Pre-Purchase'), findsAtLeastNWidgets(1));
    },
  );
}
