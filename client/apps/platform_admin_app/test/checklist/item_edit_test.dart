import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/master_library/item_edit_page.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';
import 'package:reference_data/reference_data.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'checklist_test.dart';

final Map<String, String> itemEditTestMessages = <String, String>{
  ...checklistTestMessages,
  'step.item.basics': 'Basics',
  'step.item.content': 'Source content',
  'step.item.evidence': 'Evidence rules',
  'step.item.issueOptions': 'Issue fields',
  'step.item.measurements': 'Measurement bands',
  'step.item.review': 'Review',
  'section.item.basics': 'Basics',
  'section.item.issueFields': 'Issue fields',
  'section.item.evidenceRules': 'Evidence rules',
  'section.item.measurementBands': 'Measurement bands',
  'section.item.guideImage': 'Guide image ID',
  'field.item.measurementUnit': 'Measurement unit',
  'field.item.sensorTool': 'Sensor / tool',
  'field.item.standardSpecEn': 'Standard spec',
  'field.item.maxTyreAge': 'Max tyre age (years)',
  'field.category.order': 'Category order',
  'field.item.labelEn': 'Label (English)',
  'field.item.instructionEn': 'Instruction (English)',
  'field.item.multiPoint': 'Multi-point',
  'field.item.allowFreeText': 'Allow free-text note',
  'label.category': 'Category',
  'button.item.saveDraft': 'Save draft',
  'button.item.publish': 'Publish',
  'button.item.retire': 'Retire item',
  'button.retire': 'Retire',
  'button.createDraft': 'Create draft',
  'button.save': 'Save',
  'button.cancel': 'Cancel',
  'button.back': 'Back',
  'button.close': 'Close',
  'button.retry': 'Retry',
  'status.published': 'Published',
  'alert.version.immutable': 'This published version is immutable. Create a draft to edit.',
  'dialog.retire.confirm': 'Retire this checklist item?',
  'toast.item.published': 'Item published.',
  'toast.item.retired': 'Item retired.',
  'text.needsTranslation': 'Needs translation',
  'page.translationReview.title': 'Translations',
  'page.translationReview.subtitle': 'Manage item translations in the translation review queue.',
  'page.translationReview.blocked.title': 'Translations need review',
  'page.translationReview.blocked.body': 'Complete translations before publishing this item.',
  'page.translationReview.blocked.open': 'Open translation review',
  'validation.required': 'Required.',
  'empty.title': 'No draft available',
  'error.generic': 'Something went wrong.',
};

final PlatformItemDetail w4cDraftDetail = PlatformItemDetail.fromJson(
  const <String, dynamic>{
    'item': <String, dynamic>{
      'id': 'item-1',
      'stableCode': 'ENG_OIL_LEAK',
      'categoryId': 'cat-1',
      'categoryName': 'Engine & Drivetrain',
      'label': 'Engine oil leak check',
      'status': 'DRAFT',
      'versionNo': 1,
    },
    'versions': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'iv-1',
        'versionNo': 1,
        'status': 'DRAFT',
        'label': 'Engine oil leak check',
        'instruction': 'Inspect valve cover, oil pan, and main seals.',
      },
    ],
  },
);

final PlatformItemDetail w4cPublishedDetail = PlatformItemDetail.fromJson(
  const <String, dynamic>{
    'item': <String, dynamic>{
      'id': 'item-1',
      'stableCode': 'ENG_OIL_LEAK',
      'categoryId': 'cat-1',
      'categoryName': 'Engine & Drivetrain',
      'label': 'Engine oil leak check',
      'status': 'PUBLISHED',
      'versionNo': 2,
    },
    'versions': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'iv-2',
        'versionNo': 2,
        'status': 'PUBLISHED',
        'label': 'Engine oil leak check',
        'instruction': 'Inspect valve cover, oil pan, and main seals.',
      },
    ],
  },
);

final ItemConfig w4cConfig = ItemConfig.fromJson(
  const <String, dynamic>{
    'metadata': <String, dynamic>{
      'itemId': 'item-1',
      'measurementUnit': 'bar',
      'sensorTool': 'Pressure gauge',
      'standardSpec': '2.5 - 4.5 bar at idle',
      'safetyCritical': true,
      'multiPoint': false,
      'allowFreeTextNote': true,
      'sortOrder': 10,
      'guideImageId': 'guide-1',
    },
    'evidenceRules': <Map<String, dynamic>>[],
    'issueFields': <Map<String, dynamic>>[],
    'measurementBands': <Map<String, dynamic>>[],
  },
);

class _RecordingEditApi implements PlatformConfigApi {
  _RecordingEditApi({
    PlatformItemDetail? detail,
    this.detailError,
    this.publishError,
  }) : detail = detail ?? w4cDraftDetail;

  PlatformItemDetail detail;
  final Object? detailError;
  final Object? publishError;
  final List<ItemMetadata> metadataCalls = [];
  final List<({String itemId, String versionId, String lang, String label, String instruction})>
      translationCalls = [];
  final List<String> createDraftCalls = [];
  final List<({String itemId, String versionId})> publishCalls = [];
  final List<String> retireCalls = [];

  @override
  Future<List<PlatformCategory>> categories() async => w4aCategoriesFixture;

  @override
  Future<PlatformItemDetail> itemDetail(String id) async {
    if (detailError != null) throw detailError!;
    return detail;
  }

  @override
  Future<ItemConfig> itemConfig(String itemId, String versionId) async =>
      w4cConfig;

  @override
  Future<List<OptionSet>> optionSets() async => const <OptionSet>[];

  @override
  Future<ItemMetadata> updateItemMetadata(
    String itemId,
    ItemMetadata metadata,
  ) async {
    metadataCalls.add(metadata);
    return metadata;
  }

  @override
  Future<PlatformItemDetail> updateTranslation(
    String itemId,
    String versionId,
    String lang, {
    String? label,
    String? instruction,
  }) async {
    translationCalls.add((
      itemId: itemId,
      versionId: versionId,
      lang: lang,
      label: label ?? '',
      instruction: instruction ?? '',
    ));
    return detail;
  }

  @override
  Future<PlatformItemDetail> createItemDraft(String itemId) async {
    createDraftCalls.add(itemId);
    detail = w4cDraftDetail;
    return detail;
  }

  @override
  Future<PlatformItemVersion> publishItemVersion(
    String itemId,
    String versionId,
  ) async {
    publishCalls.add((itemId: itemId, versionId: versionId));
    if (publishError != null) throw publishError!;
    return detail.versions.first;
  }

  @override
  Future<PlatformItem> retireItem(String itemId) async {
    retireCalls.add(itemId);
    return detail.item;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> _pumpEditRouter(
  WidgetTester tester, {
  required Size size,
  required _RecordingEditApi api,
  String initialLocation = '/checklist/items/item-1/edit',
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
        path: '/checklist/items',
        builder: (_, _) => const Scaffold(body: Text('ITEMS_INDEX')),
        routes: [
          GoRoute(
            path: ':id/edit',
            builder: (_, state) => ItemEditPage(
              itemId: state.pathParameters['id'] ?? '',
              stepSlug: state.uri.queryParameters['step'],
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/configuration/translations',
        builder: (_, _) => const Scaffold(body: Text('TRANSLATION_REVIEW')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: platformBaseOverrides(
        messages: itemEditTestMessages,
        extra: [
          platformConfigApiProvider.overrideWithValue(api),
          enumsProvider('result').overrideWith(
            (_) async => const <ReferenceRecord>[
              ReferenceRecord(
                code: 'PASS',
                labelKey: 'resultPass',
                tone: 'success',
                order: 1,
                selectable: true,
              ),
            ],
          ),
        ],
      ),
      child: UiStringsScope(
        strings: UiStrings.fromMessages(itemEditTestMessages),
        child: MaterialApp.router(
          theme: platformTheme(),
          locale: locale,
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, inner) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: inner ?? const SizedBox.shrink(),
          ),
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('deep-linked steps & phone segmented vs desktop rail & pills', (
    tester,
  ) async {
    final api = _RecordingEditApi();
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=content',
    );
    expect(find.byKey(const Key('item-edit-step-rail')), findsOneWidget);
    expect(find.byKey(const Key('item-edit-content-card')), findsOneWidget);
    expect(find.byKey(const Key('item-edit-status-pill')), findsOneWidget);
    expect(find.byKey(const Key('item-edit-version-pill')), findsOneWidget);

    await _pumpEditRouter(
      tester,
      size: const Size(390, 844),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=basics',
    );
    expect(find.byKey(const Key('item-edit-step-segmented')), findsOneWidget);
    expect(find.byType(PtFloatingAction), findsOneWidget);
  });

  testWidgets('basics and source content save send exact legacy payloads', (
    tester,
  ) async {
    final api = _RecordingEditApi();
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=basics',
    );

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('item-edit-unit')),
        matching: find.byType(TextField),
      ),
      'kPa',
    );
    await tester.tap(find.byKey(const Key('item-edit-primary')));
    await tester.pumpAndSettle();

    expect(api.metadataCalls.length, 1);
    expect(api.metadataCalls.first.measurementUnit, 'kPa');
    expect(api.metadataCalls.first.sensorTool, 'Pressure gauge');
    expect(api.metadataCalls.first.standardSpec, '2.5 - 4.5 bar at idle');
    expect(api.metadataCalls.first.safetyCritical, true);
    expect(api.metadataCalls.first.allowFreeTextNote, true);
    expect(api.metadataCalls.first.sortOrder, 10);
    expect(api.metadataCalls.first.guideImageId, 'guide-1');

    await tester.tap(find.byKey(const Key('item-edit-step-content')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('item-edit-label')),
        matching: find.byType(TextField),
      ),
      'Updated oil check',
    );
    await tester.tap(find.byKey(const Key('item-edit-content-save')));
    await tester.pumpAndSettle();

    expect(api.translationCalls.length, 1);
    expect(api.translationCalls.first.lang, 'en');
    expect(api.translationCalls.first.label, 'Updated oil check');
  });

  testWidgets('published version shows immutable banner and creates draft', (
    tester,
  ) async {
    final api = _RecordingEditApi(detail: w4cPublishedDetail);
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    expect(
      find.byKey(const Key('item-edit-immutable-banner')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('item-edit-immutable-create-draft')),
    );
    await tester.pumpAndSettle();

    expect(api.createDraftCalls, ['item-1']);
    expect(find.byKey(const Key('item-edit-immutable-banner')), findsNothing);
  });

  testWidgets('publish gate shows translation dialog on TRANSLATION_REVIEW_REQUIRED', (
    tester,
  ) async {
    final api = _RecordingEditApi(
      publishError: const AppFailure(
        statusCode: 409,
        code: 'TRANSLATION_REVIEW_REQUIRED',
        messageKey: 'page.translationReview.blocked.body',
      ),
    );
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=review',
    );

    await tester.tap(find.byKey(const Key('item-edit-primary')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('item-edit-publish-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(api.publishCalls.length, 1);
    expect(find.text('Translations need review'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('retire confirm calls retireItem and routes back to items', (
    tester,
  ) async {
    final api = _RecordingEditApi();
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=review',
    );

    await tester.ensureVisible(find.byKey(const Key('item-edit-retire')));
    await tester.tap(find.byKey(const Key('item-edit-retire')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('item-edit-retire-confirm')));
    await tester.pumpAndSettle();

    expect(api.retireCalls, ['item-1']);
    expect(find.text('ITEMS_INDEX'), findsOneWidget);
  });

  testWidgets('not found, RTL, and 200% scale render cleanly', (tester) async {
    final notFoundApi = _RecordingEditApi(
      detailError: const AppFailure(
        statusCode: 404,
        code: 'NOT_FOUND',
        messageKey: 'error.generic',
      ),
    );
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: notFoundApi,
    );
    expect(find.byKey(const Key('item-edit-not-found')), findsOneWidget);

    final okApi = _RecordingEditApi();
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      textScale: 2.0,
      overrides: platformBaseOverrides(
        messages: itemEditTestMessages,
        extra: [platformConfigApiProvider.overrideWithValue(okApi)],
      ),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expect(tester.takeException(), isNull);
  });
}
