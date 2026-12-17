import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/templates/template_builder_page.dart';
import 'package:platform_admin_app/src/features/templates/templates_page.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import '../support/overrides.dart';
import 'checklist_test.dart';

final Map<String, String> templatesTestMessages = <String, String>{
  ...checklistTestMessages,
  'page.templates.title': 'Templates',
  'page.templates.helper': 'Reusable inspection templates.',
  'page.templates.create': 'New template',
  'dialog.template.create.title': 'Create template',
  'field.template.name': 'Template name',
  'field.template.code': 'Template code',
  'field.template.description': 'Description',
  'filter.template.searchItems': 'Search templates',
  'checklist.templates.emptyTitle': 'No templates yet',
  'checklist.templates.emptyBody': 'Create your first inspection template.',
  'checklist.templates.version': 'versions',
  'templatesCountOne': '{count} template',
  'templatesCountMany': '{count} templates',
  'templateItemsOne': '{count} item',
  'templateItemsMany': '{count} items',
  'templateVersionsOne': '{count} version',
  'templateVersionsMany': '{count} versions',
  'checklist.templates.structure': 'Items by category',
  'checklist.templates.readinessNeedsCategories': 'Select at least one category',
  'step.template.categories': 'Categories',
  'empty.template.category': 'No items in this category yet.',
  'page.template.builder.title': 'Template details',
  'page.template.progress.items': 'items',
  'button.template.publish': 'Publish',
  'button.template.approve': 'Approve',
  'button.template.reject': 'Reject',
  'button.template.addItem': 'Add item',
  'button.createDraft': 'Create draft',
  'button.retire': 'Retire',
  'dialog.retire.confirm': 'Retire this template?',
  'alert.version.immutable': 'This version is read-only.',
  'page.translationReview.issueReason': 'Reason',
  'page.translationReview.blocked.title': 'Translations need review',
  'page.translationReview.blocked.body': 'Complete translations first.',
  'page.translationReview.blocked.open': 'Open translation review',
  'activity.action.templateCreated': 'Template created.',
  'activity.action.templateUpdated': 'Template updated.',
  'activity.action.templateDraftCreated': 'Draft created.',
  'activity.action.templateItemsReplaced': 'Structure saved.',
  'activity.action.templatePublishRequested': 'Template submitted.',
  'activity.action.templatePublished': 'Template published.',
  'activity.action.templatePublishRejected': 'Template rejected.',
  'activity.action.templateRetired': 'Template retired.',
  'validation.required': 'Required.',
  'empty.search': 'No matching templates',
  'filter.search': 'Search',
  'filter.all': 'All',
  'status.published': 'Published',
  'button.save': 'Save',
  'button.cancel': 'Cancel',
  'button.back': 'Back',
  'button.retry': 'Retry',
  'button.close': 'Close',
  'button.delete': 'Delete',
  'button.next': 'List',
  'button.previous': 'Grid',
  'button.moveUp': 'Move up',
  'button.moveDown': 'Move down',
  'state.error': 'Something went wrong.',
};

final List<PlatformTemplateSummary> w5TemplatesFixture = <PlatformTemplateSummary>[
  PlatformTemplateSummary.fromJson(const <String, dynamic>{
    'id': 'tpl-1',
    'code': 'PRE_PURCHASE_120',
    'name': '120-Point Pre-Purchase',
    'description': 'Full vehicle inspection template',
    'status': 'ACTIVE',
    'currentPublishedVersionId': 'tv-1',
    'versionCount': 2,
    'currentVersionNo': 2,
    'versions': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'tv-2',
        'versionNo': 2,
        'status': 'DRAFT',
      },
      <String, dynamic>{
        'id': 'tv-1',
        'versionNo': 1,
        'status': 'PUBLISHED',
        'publishedAt': '2026-11-20T10:00:00Z',
      },
    ],
    'categories': <Map<String, dynamic>>[
      <String, dynamic>{
        'categoryId': 'cat-1',
        'categoryCode': 'ENGINE_BAY',
        'name': 'Engine & Drivetrain',
        'sortOrder': 1,
        'itemCount': 1,
        'includedCount': 1,
        'included': true,
      },
    ],
  }),
  PlatformTemplateSummary.fromJson(const <String, dynamic>{
    'id': 'tpl-2',
    'code': 'ANNUAL_SAFETY',
    'name': 'Annual Safety Check',
    'description': 'Quick annual inspection',
    'status': 'DRAFT',
    'versionCount': 1,
    'currentVersionNo': 1,
    'versions': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'tv-3',
        'versionNo': 1,
        'status': 'DRAFT',
      },
    ],
    'categories': <Map<String, dynamic>>[],
  }),
];

final PlatformTemplateSummary w5PendingSummaryFixture =
    PlatformTemplateSummary.fromJson(const <String, dynamic>{
      'id': 'tpl-1',
      'code': 'PRE_PURCHASE_120',
      'name': '120-Point Pre-Purchase',
      'description': 'Full vehicle inspection template',
      'status': 'ACTIVE',
      'currentPublishedVersionId': 'tv-1',
      'versionCount': 2,
      'currentVersionNo': 2,
      'submittedById': 'platform-admin-1',
      'submittedBy': 'Amina Al Mansoor',
      'submittedAt': '2026-12-13T10:30:00',
      'versions': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'tv-2',
          'versionNo': 2,
          'status': 'PENDING_APPROVAL',
        },
        <String, dynamic>{
          'id': 'tv-1',
          'versionNo': 1,
          'status': 'PUBLISHED',
          'publishedAt': '2026-11-20T10:00:00Z',
        },
      ],
      'categories': <Map<String, dynamic>>[],
    });

final PlatformTemplateVersion w5DraftVersionFixture =
    PlatformTemplateVersion.fromJson(const <String, dynamic>{
      'id': 'tv-2',
      'templateId': 'tpl-1',
      'versionNo': 2,
      'status': 'DRAFT',
      'categoryCount': 1,
      'itemCount': 1,
      'categories': <Map<String, dynamic>>[
        <String, dynamic>{
          'categoryId': 'cat-1',
          'categoryCode': 'ENGINE_BAY',
          'name': 'Engine & Drivetrain',
          'sortOrder': 1,
          'itemCount': 1,
          'includedCount': 1,
          'included': true,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ti-1',
              'itemId': 'item-1',
              'itemVersionId': 'iv-1',
              'itemCode': 'ENG_OIL_LEAK',
              'label': 'Engine oil leak check',
              'categoryId': 'cat-1',
              'sortOrder': 1,
              'included': true,
              'itemStatus': 'PUBLISHED',
            },
          ],
        },
      ],
    });

final PlatformTemplateVersion w5PublishedVersionFixture =
    PlatformTemplateVersion.fromJson(const <String, dynamic>{
      'id': 'tv-1',
      'templateId': 'tpl-1',
      'versionNo': 1,
      'status': 'PUBLISHED',
      'publishedAt': '2026-11-20T10:00:00Z',
      'categoryCount': 1,
      'itemCount': 1,
      'categories': <Map<String, dynamic>>[
        <String, dynamic>{
          'categoryId': 'cat-1',
          'categoryCode': 'ENGINE_BAY',
          'name': 'Engine & Drivetrain',
          'sortOrder': 1,
          'itemCount': 1,
          'includedCount': 1,
          'included': true,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ti-1',
              'itemId': 'item-1',
              'itemVersionId': 'iv-1',
              'itemCode': 'ENG_OIL_LEAK',
              'label': 'Engine oil leak check',
              'categoryId': 'cat-1',
              'sortOrder': 1,
              'included': true,
              'itemStatus': 'PUBLISHED',
            },
          ],
        },
      ],
    });

final PlatformTemplateVersion w5PendingVersionFixture =
    PlatformTemplateVersion.fromJson(const <String, dynamic>{
      'id': 'tv-2',
      'templateId': 'tpl-1',
      'versionNo': 2,
      'status': 'PENDING_APPROVAL',
      'categoryCount': 1,
      'itemCount': 1,
      'categories': <Map<String, dynamic>>[],
    });

class _RecordingTemplatesApi implements PlatformConfigApi {
  _RecordingTemplatesApi({
    List<PlatformTemplateSummary>? templates,
    PlatformTemplateSummary? detail,
    PlatformTemplateVersion? version,
    this.templatesError,
    this.publishError,
  }) : templates = templates ?? w5TemplatesFixture,
       detail = detail ?? w5TemplatesFixture.first,
       version = version ?? w5DraftVersionFixture;

  final List<PlatformTemplateSummary> templates;
  final PlatformTemplateSummary detail;
  final PlatformTemplateVersion version;
  final Object? templatesError;
  final Object? publishError;

  final List<({String code, String name, String description})> createCalls = [];
  final List<
    ({
      String id,
      String name,
      String description,
      Map<String, Map<String, String>> translations,
    })
  >
  updateCalls = [];
  final List<List<Map<String, dynamic>>> categoriesCalls = [];
  final List<List<Map<String, dynamic>>> itemsCalls = [];
  final List<String> draftCalls = [];
  final List<String> publishCalls = [];
  final List<String> approveCalls = [];
  final List<({String versionId, String reason})> rejectCalls = [];
  final List<String> retireCalls = [];
  final List<({String templateId, String versionId, bool enabled})>
  selfServiceCalls = [];

  @override
  Future<List<PlatformTemplateSummary>> masterTemplates({
    bool publishedOnly = false,
    String? status,
  }) async {
    if (templatesError != null) throw templatesError!;
    if (status == 'PENDING_APPROVAL') {
      return templates
          .where((t) => t.pendingApprovalVersion != null)
          .toList(growable: false);
    }
    return templates;
  }

  @override
  Future<PlatformTemplateSummary> masterTemplate(String id) async => detail;

  @override
  Future<PlatformTemplateVersion> masterTemplateVersion(
    String templateId,
    String versionId,
  ) async =>
      versionId == 'tv-1' ? w5PublishedVersionFixture : version;

  @override
  Future<List<PlatformCategory>> categories() async => w4aCategoriesFixture;

  @override
  Future<List<PlatformItem>> items({
    String search = '',
    String categoryId = '',
    String status = '',
  }) async => [
    ...fixtureItems,
    PlatformItem.fromJson(const <String, dynamic>{
      'id': 'item-2',
      'stableCode': 'COOLANT_LEVEL',
      'categoryId': 'cat-1',
      'label': 'Coolant level',
      'status': 'PUBLISHED',
      'currentVersion': <String, dynamic>{
        'id': 'iv-2',
        'versionNo': 1,
        'status': 'PUBLISHED',
        'label': 'Coolant level',
      },
    }),
  ];

  @override
  Future<PlatformItemDetail> itemDetail(String id) async =>
      PlatformItemDetail.fromJson(<String, dynamic>{
        'item': <String, dynamic>{
          'id': id,
          'stableCode': 'COOLANT_LEVEL',
          'categoryId': 'cat-1',
          'label': 'Coolant level',
          'status': 'PUBLISHED',
        },
        'versions': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'iv-2',
            'versionNo': 1,
            'status': 'PUBLISHED',
            'label': 'Coolant level',
          },
        ],
      });

  @override
  Future<PlatformTemplateSummary> createMasterTemplate({
    required String code,
    required String name,
    String? description,
  }) async {
    createCalls.add((code: code, name: name, description: description ?? ''));
    return PlatformTemplateSummary(
      id: 'tpl-new',
      code: code,
      name: name,
      description: description,
      status: 'DRAFT',
      versionCount: 1,
      versions: const [],
      categories: const [],
    );
  }

  @override
  Future<PlatformTemplateSummary> updateMasterTemplate(
    String id, {
    required String name,
    String? description,
    Map<String, Map<String, String>> translations = const {},
  }) async {
    updateCalls.add((
      id: id,
      name: name,
      description: description ?? '',
      translations: translations,
    ));
    return detail;
  }

  @override
  Future<PlatformTemplateVersion> replaceMasterTemplateCategories(
    String templateId,
    String versionId,
    List<Map<String, dynamic>> categories,
  ) async {
    categoriesCalls.add(categories);
    return version;
  }

  @override
  Future<PlatformTemplateVersion> replaceMasterTemplateItems(
    String templateId,
    String versionId,
    List<Map<String, dynamic>> items,
  ) async {
    itemsCalls.add(items);
    return version;
  }

  @override
  Future<PlatformTemplateVersion> updateMasterTemplateSelfService(
    String templateId,
    String versionId,
    bool enabled,
  ) async {
    selfServiceCalls.add((
      templateId: templateId,
      versionId: versionId,
      enabled: enabled,
    ));
    return PlatformTemplateVersion(
      id: version.id,
      templateId: version.templateId,
      versionNo: version.versionNo,
      status: version.status,
      publishedAt: version.publishedAt,
      publishedBy: version.publishedBy,
      selfServiceEnabled: enabled,
      categoryCount: version.categoryCount,
      itemCount: version.itemCount,
      categories: version.categories,
    );
  }

  @override
  Future<PlatformTemplateSummary> createMasterTemplateDraft(String id) async {
    draftCalls.add(id);
    return detail;
  }

  @override
  Future<PlatformTemplateSummary> publishMasterTemplate(
    String templateId,
    String versionId,
  ) async {
    publishCalls.add(versionId);
    if (publishError != null) throw publishError!;
    return detail;
  }

  @override
  Future<PlatformTemplateSummary> approveMasterTemplate(
    String templateId,
    String versionId,
  ) async {
    approveCalls.add(versionId);
    return detail;
  }

  @override
  Future<PlatformTemplateSummary> rejectMasterTemplate(
    String templateId,
    String versionId, {
    String? reason,
  }) async {
    rejectCalls.add((versionId: versionId, reason: reason ?? ''));
    return detail;
  }

  @override
  Future<PlatformTemplateSummary> retireMasterTemplate(String id) async {
    retireCalls.add(id);
    return detail;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> _pumpTemplatesRouter(
  WidgetTester tester, {
  required Size size,
  required _RecordingTemplatesApi api,
  String initialLocation = '/checklist/templates',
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
        path: '/checklist/templates',
        builder: (_, state) => inShell(
          '/checklist/templates',
          TemplatesPage(
            initialQuery: state.uri.queryParameters['q'] ?? '',
            initialStatus: state.uri.queryParameters['status'] ?? '',
            initialView: state.uri.queryParameters['view'] ?? '',
          ),
        ),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, state) => inShell(
              '/checklist/templates',
              TemplateBuilderPage(
                templateId: state.pathParameters['id']!,
                initialVersionId: state.uri.queryParameters['versionId'],
              ),
            ),
          ),
        ],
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
      overrides: platformBaseOverrides(
        messages: templatesTestMessages,
        extra: [
          platformConfigApiProvider.overrideWithValue(api),
          masterTemplatesProvider.overrideWith((_) => api.masterTemplates()),
          masterTemplateDetailProvider.overrideWith(
            (_, id) => api.masterTemplate(id),
          ),
          masterTemplateVersionProvider.overrideWith(
            (_, k) => api.masterTemplateVersion(k.templateId, k.versionId),
          ),
          categoriesProvider.overrideWith((_) => api.categories()),
          itemsProvider.overrideWith(
            (_, q) => api.items(
              search: q.search,
              categoryId: q.categoryId,
              status: q.status,
            ),
          ),
        ],
      ),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(templatesTestMessages),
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
  testWidgets('index search/status/view URL, row tap, and create auto-code', (
    tester,
  ) async {
    final api = _RecordingTemplatesApi();
    final router = await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    expect(find.byKey(const Key('template-row-PRE_PURCHASE_120')), findsOneWidget);
    expect(find.byKey(const Key('template-row-ANNUAL_SAFETY')), findsOneWidget);
    expect(find.text('2 templates · 1 published · 2 versions'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('0 items'), findsOneWidget);
    expect(find.text('2 versions'), findsOneWidget);
    expect(find.text('1 version'), findsOneWidget);

    await tester.tap(find.byKey(const Key('templates-view-grid')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('template-card-PRE_PURCHASE_120')), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.queryParameters['view'], 'grid');

    await tester.tap(find.byKey(const Key('templates-status-DRAFT')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('template-card-ANNUAL_SAFETY')), findsOneWidget);
    expect(find.byKey(const Key('template-card-PRE_PURCHASE_120')), findsNothing);

    await tester.tap(find.byKey(const Key('templates-status-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('templates-view-list')));
    await tester.pumpAndSettle();

    // Create sheet with auto-slugged code
    await tester.tap(find.byKey(const Key('templates-create')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('template-create-name')),
        matching: find.byType(TextField),
      ),
      'EV Battery Check',
    );
    await tester.pumpAndSettle();
    expect(find.text('EV_BATTERY_CHECK'), findsOneWidget);
    await tester.tap(find.byKey(const Key('template-create-submit')));
    await tester.pumpAndSettle();

    expect(api.createCalls.length, 1);
    expect(api.createCalls.first.code, 'EV_BATTERY_CHECK');
    expect(router.routeInformationProvider.value.uri.path, '/checklist/templates/tpl-new');
  });

  testWidgets('builder saves details, structure, and runs lifecycle actions', (
    tester,
  ) async {
    final api = _RecordingTemplatesApi();
    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/templates/tpl-1',
    );

    // Save details
    expect(
      find.byKey(const Key('template-builder-translation-tabs')),
      findsOneWidget,
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('template-builder-name')),
        matching: find.byType(TextField),
      ),
      '120-Point Updated',
    );
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('inline-translation-input-ar-name')),
        matching: find.byType(TextField),
      ),
      'اسم محدث',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('template-builder-save-details')));
    await tester.pumpAndSettle();
    expect(api.updateCalls.length, 1);
    expect(api.updateCalls.first.name, '120-Point Updated');
    expect(api.updateCalls.first.translations['name']?['ar'], 'اسم محدث');

    expect(find.byKey(const Key('template-cat-add-item-ENGINE_BAY')), findsOneWidget);

    // Add item from picker and save structure
    await tester.ensureVisible(
      find.byKey(const Key('template-cat-add-item-ENGINE_BAY')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('template-cat-add-item-ENGINE_BAY')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('template-picker-item-COOLANT_LEVEL')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('template-item-row-COOLANT_LEVEL')), findsOneWidget);

    await tester.tap(find.byKey(const Key('template-builder-save-structure')));
    await tester.pumpAndSettle();
    expect(api.categoriesCalls.length, 1);
    expect(api.itemsCalls.length, 1);
    expect(api.itemsCalls.first.length, 2);

    // Publish confirm
    await tester.ensureVisible(
      find.byKey(const Key('template-builder-primary')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('template-builder-primary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('template-publish-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('template-publish-confirm')));
    await tester.pumpAndSettle();
    expect(api.publishCalls, ['tv-2']);
  });

  testWidgets('builder toggles the technician self-service opt-in', (
    tester,
  ) async {
    final api = _RecordingTemplatesApi();
    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/templates/tpl-1',
    );

    const checkboxKey = Key('template-builder-self-service-checkbox');
    await tester.ensureVisible(find.byKey(checkboxKey));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byKey(checkboxKey)).value, isFalse);

    await tester.tap(find.byKey(checkboxKey));
    await tester.pumpAndSettle();

    expect(api.selfServiceCalls.length, 1);
    expect(api.selfServiceCalls.first.templateId, 'tpl-1');
    expect(api.selfServiceCalls.first.versionId, 'tv-2');
    expect(api.selfServiceCalls.first.enabled, isTrue);
  });

  testWidgets('pending approval mode lists submitter and diff summary', (
    tester,
  ) async {
    final api = _RecordingTemplatesApi(
      templates: <PlatformTemplateSummary>[
        w5PendingSummaryFixture,
        w5TemplatesFixture[1],
      ],
      detail: w5PendingSummaryFixture,
      version: w5PendingVersionFixture,
    );
    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/templates?status=PENDING_APPROVAL',
    );

    expect(
      find.byKey(const Key('templates-status-PENDING_APPROVAL')),
      findsOneWidget,
    );
    expect(find.text('120-Point Pre-Purchase'), findsOneWidget);
    expect(find.text('Annual Safety Check'), findsNothing);
    expect(find.textContaining('Amina Al Mansoor'), findsWidgets);
    expect(
      find.byKey(const Key('template-pending-diff-summary')),
      findsOneWidget,
    );
  });

  testWidgets('pending approval empty state explains the reviewer queue', (
    tester,
  ) async {
    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: _RecordingTemplatesApi(templates: const []),
      initialLocation: '/checklist/templates?status=PENDING_APPROVAL',
    );

    expect(
      find.byKey(const Key('templates-pending-empty')),
      findsOneWidget,
    );
    expect(find.text('Nothing waiting for approval'), findsOneWidget);
  });

  testWidgets('self-submitted pending version disables approve with explanation', (
    tester,
  ) async {
    final pendingApi = _RecordingTemplatesApi(
      detail: w5PendingSummaryFixture,
      version: w5PendingVersionFixture,
    );
    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: pendingApi,
      initialLocation: '/checklist/templates/tpl-1?versionId=tv-2',
    );

    expect(
      find.byKey(const Key('template-builder-self-approval')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('template-diff-section')), findsOneWidget);
    expect(find.byKey(const Key('template-builder-primary')), findsNothing);
    expect(pendingApi.approveCalls, isEmpty);
  });

  testWidgets('builder shows translation dialog, read-only banner, and pending approve/reject', (
    tester,
  ) async {
    final gateApi = _RecordingTemplatesApi(
      publishError: const AppFailure(
        statusCode: 400,
        code: 'TRANSLATION_REVIEW_REQUIRED',
        messageKey: 'page.translationReview.blocked.body',
      ),
    );
    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: gateApi,
      initialLocation: '/checklist/templates/tpl-1',
    );

    await tester.tap(find.byKey(const Key('template-builder-primary')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('template-publish-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Translations need review'), findsOneWidget);

    // Selecting published version shows read-only banner
    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: _RecordingTemplatesApi(),
      initialLocation: '/checklist/templates/tpl-1?versionId=tv-1',
    );
    expect(find.byKey(const Key('template-builder-readonly-banner')), findsOneWidget);

    // Pending approval shows Approve primary and Reject in overflow
    final pendingApi = _RecordingTemplatesApi(version: w5PendingVersionFixture);
    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: pendingApi,
      initialLocation: '/checklist/templates/tpl-1',
    );
    expect(find.text('Approve'), findsOneWidget);
    await tester.tap(find.byKey(const Key('template-builder-overflow')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('template-reject-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('template-reject-confirm')));
    await tester.pumpAndSettle();
    expect(pendingApi.rejectCalls.length, 1);
  });

  testWidgets('empty, no-results, error, phone floating primary, RTL, 200%', (
    tester,
  ) async {
    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: _RecordingTemplatesApi(
        templatesError: const AppFailure(
          statusCode: 500,
          code: 'ERR',
          messageKey: 'state.error',
        ),
      ),
    );
    expect(find.byKey(const Key('templates-error')), findsOneWidget);

    await _pumpTemplatesRouter(
      tester,
      size: const Size(1440, 900),
      api: _RecordingTemplatesApi(templates: const []),
    );
    expect(find.byKey(const Key('templates-empty')), findsOneWidget);

    final api = _RecordingTemplatesApi();
    await _pumpTemplatesRouter(
      tester,
      size: const Size(390, 844),
      api: api,
      locale: const Locale('ar'),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(PtFloatingAction), findsOneWidget);
  });
}
