import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/checklist/checklist_chrome.dart';
import 'package:platform_admin_app/src/features/master_library/item_create_page.dart';
import 'package:platform_admin_app/src/features/master_library/item_presets.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';
import 'package:reference_data/reference_data.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'checklist_test.dart';

final Map<String, String> itemCreateTestMessages = <String, String>{
  ...checklistTestMessages,
  'page.item.create.title': 'New item',
  'section.item.create.required': 'Required fields',
  'section.item.create.identity': 'Identity',
  'section.item.create.content': 'Source content',
  'section.item.create.contentBody': 'Label and instruction technicians read.',
  'section.item.create.optional': 'Advanced flags',
  'section.item.create.optionalBody': 'Safety, multi-point, and note behavior.',
  'section.item.create.preview': 'Live preview',
  'section.item.create.previewBody': 'How this item appears in the library.',
  'section.item.create.next': 'What happens next',
  'section.item.create.nextBody': 'Configure evidence rules, issue fields, measurement bands, and translations before publishing.',
  'field.item.code': 'Stable code',
  'field.item.codeHelper': 'Uppercase identifier, max 60 chars.',
  'field.category.select': 'Select category',
  'label.category': 'Category',
  'field.item.labelEn': 'Label (English)',
  'field.item.instructionEn': 'Instruction (English)',
  'field.item.instructionHelper': 'Short step-by-step instruction.',
  'field.item.measurementUnit': 'Measurement unit',
  'field.item.unitHelper': 'e.g. mm, bar, V',
  'field.item.sensorTool': 'Sensor / tool',
  'field.item.sensorHelper': 'e.g. Caliper, OBD scanner',
  'field.item.multiPoint': 'Multi-point',
  'field.item.allowFreeText': 'Allow free-text note',
  'preview.item.empty': 'Enter a code, category, and label to preview.',
  'button.item.createDraft': 'Create draft',
  'button.item.createPublish': 'Create & publish',
  'button.back': 'Back',
  'button.close': 'Close',
  'validation.required': 'Required.',
  'toast.item.created': 'Item created as draft.',
  'toast.item.published': 'Item created and published.',
  'state.error': 'Something went wrong.',
  'page.translationReview.blocked.title': 'Translations need review',
  'page.translationReview.blocked.body':
      'Complete translations before publishing this item.',
  'page.translationReview.blocked.open': 'Open translation review',
  'label.evidenceType.none': 'None',
  'filter.search': 'Search',
  'button.edit': 'Choose',
};

final List<OptionSet> w4c1UnitOptionSetsFixture = <OptionSet>[
  OptionSet.fromJson(const <String, dynamic>{
    'id': 'os-unit',
    'code': 'UNIT',
    'name': 'Measurement Units',
    'status': 'ACTIVE',
    'sortOrder': 1,
    'values': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'u-bar',
        'code': 'BAR',
        'label': 'bar',
        'status': 'ACTIVE',
        'sortOrder': 1,
      },
      <String, dynamic>{
        'id': 'u-mm',
        'code': 'MM',
        'label': 'mm',
        'status': 'ACTIVE',
        'sortOrder': 2,
      },
    ],
  }),
];

final List<PlatformEquipment> w4c1EquipmentFixture = <PlatformEquipment>[
  PlatformEquipment.fromJson(const <String, dynamic>{
    'id': 'eq-1',
    'code': 'PRESSURE_TESTER',
    'status': 'ACTIVE',
    'sortOrder': 1,
    'labelEn': 'Pressure Tester',
    'label': 'Pressure Tester',
  }),
  PlatformEquipment.fromJson(const <String, dynamic>{
    'id': 'eq-2',
    'code': 'OBD_SCANNER',
    'status': 'ACTIVE',
    'sortOrder': 2,
    'labelEn': 'OBD Scanner',
    'label': 'OBD Scanner',
  }),
  PlatformEquipment.fromJson(const <String, dynamic>{
    'id': 'eq-retired',
    'code': 'OLD_GAUGE',
    'status': 'RETIRED',
    'sortOrder': 3,
    'labelEn': 'Old Gauge',
    'label': 'Old Gauge',
  }),
];

final PlatformItemDetail w4bCreatedDetail = PlatformItemDetail.fromJson(
  const <String, dynamic>{
    'item': <String, dynamic>{
      'id': 'item-created',
      'stableCode': 'OIL_PRESSURE_TEST',
      'categoryId': 'cat-1',
      'categoryName': 'Engine & Drivetrain',
      'label': 'Oil pressure test',
      'status': 'DRAFT',
      'versionNo': 1,
    },
    'versions': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'ver-1',
        'versionNo': 1,
        'status': 'DRAFT',
        'label': 'Oil pressure test',
      },
    ],
  },
);

class _RecordingCreateApi implements PlatformConfigApi {
  _RecordingCreateApi({this.publishError});

  final Object? publishError;
  final List<Map<String, dynamic>> createCalls = [];
  final List<({String itemId, String versionId})> publishCalls = [];

  @override
  Future<List<PlatformCategory>> categories() async => w4aCategoriesFixture;

  @override
  Future<List<OptionSet>> optionSets() async => w4c1UnitOptionSetsFixture;

  @override
  Future<List<PlatformEquipment>> equipment() async => w4c1EquipmentFixture;

  @override
  Future<PlatformItemDetail> createItem(Map<String, dynamic> body) async {
    createCalls.add(body);
    return w4bCreatedDetail;
  }

  @override
  Future<PlatformItemVersion> publishItemVersion(
    String itemId,
    String versionId,
  ) async {
    publishCalls.add((itemId: itemId, versionId: versionId));
    if (publishError != null) throw publishError!;
    return w4bCreatedDetail.versions.first;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> _pumpCreateRouter(
  WidgetTester tester, {
  required Size size,
  required _RecordingCreateApi api,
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
    initialLocation: '/checklist/items/new',
    routes: [
      GoRoute(
        path: '/checklist/items',
        builder: (_, _) => const Scaffold(body: Text('ITEMS_INDEX')),
        routes: [
          GoRoute(
            path: 'new',
            builder: (_, _) =>
                inShell('/checklist/items', const ItemCreatePage()),
          ),
          GoRoute(
            path: ':id/edit',
            builder: (_, state) =>
                Scaffold(body: Text('ITEM_EDIT:${state.pathParameters['id']}')),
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
        messages: itemCreateTestMessages,
        extra: [
          platformConfigApiProvider.overrideWithValue(api),
          enumsProvider('result').overrideWith(
            (_) async => const <ReferenceRecord>[
              ReferenceRecord(
                code: 'NO_ISSUE_OBSERVED',
                labelKey: 'resultPass',
                tone: 'success',
                order: 1,
                selectable: true,
              ),
              ReferenceRecord(
                code: 'ATTENTION_RECOMMENDED',
                labelKey: 'resultAttention',
                tone: 'warning',
                order: 2,
                selectable: true,
              ),
              ReferenceRecord(
                code: 'DEFECT_FOUND',
                labelKey: 'resultDefect',
                tone: 'danger',
                order: 3,
                selectable: true,
              ),
              ReferenceRecord(
                code: 'NOT_CHECKED',
                labelKey: 'resultNotChecked',
                tone: 'neutral',
                order: 4,
                selectable: true,
              ),
              ReferenceRecord(
                code: 'NOT_APPLICABLE',
                labelKey: 'resultNotApplicable',
                tone: 'neutral',
                order: 5,
                selectable: true,
              ),
              ReferenceRecord(
                code: 'COULD_NOT_VERIFY',
                labelKey: 'resultCouldNotVerify',
                tone: 'neutral',
                order: 6,
                selectable: true,
              ),
            ],
          ),
        ],
      ),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(itemCreateTestMessages),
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
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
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

Future<void> _fillRequiredFields(WidgetTester tester) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('item-new-label')),
      matching: find.byType(TextField),
    ),
    'Oil pressure test',
  );
  await tester.pumpAndSettle();

  await tester.ensureVisible(find.byKey(const Key('item-new-category')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('item-new-category')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Engine & Drivetrain').last);
  await tester.pumpAndSettle();
}

Future<void> _tapPublish(WidgetTester tester) async {
  final button = find.byKey(const Key('item-create-publish'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
}

void main() {
  testWidgets('validation requires category and label', (tester) async {
    final api = _RecordingCreateApi();
    await _pumpCreateRouter(tester, size: const Size(1440, 900), api: api);

    await tester.tap(find.byKey(const Key('item-create-draft')));
    await tester.pumpAndSettle();
    expect(find.text('Required.'), findsNWidgets(2));
    expect(api.createCalls, isEmpty);

    // Category empty still blocks even when the label is filled
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('item-new-label')),
        matching: find.byType(TextField),
      ),
      'Oil pressure test',
    );
    await tester.tap(find.byKey(const Key('item-create-draft')));
    await tester.pumpAndSettle();
    expect(find.text('Required.'), findsOneWidget);
    expect(api.createCalls, isEmpty);
  });

  testWidgets('create draft sends exact legacy payload and toggle flags', (
    tester,
  ) async {
    final api = _RecordingCreateApi();
    final router = await _pumpCreateRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    await _fillRequiredFields(tester);
    // Checklist preset opens Advanced by default; no toggle tap needed.
    await tester.ensureVisible(find.byKey(const Key('item-new-toggle-safety')));
    await tester.tap(find.byKey(const Key('item-new-toggle-safety')));
    await tester.tap(find.byKey(const Key('item-new-toggle-multipoint')));
    expect(find.byKey(const Key('item-new-toggle-freetext')), findsOneWidget);
    expect(find.byKey(const Key('item-new-unit')), findsOneWidget);
    expect(find.byKey(const Key('item-new-sensor')), findsOneWidget);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('item-unit-dropdown')));
    await tester.tap(find.byKey(const Key('item-unit-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('bar').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('item-tool-picker')));
    await tester.tap(find.byKey(const Key('item-tool-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('item-tool-option-PRESSURE_TESTER')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('item-create-draft')));
    await tester.tap(find.byKey(const Key('item-create-draft')));
    await tester.pumpAndSettle();

    expect(api.createCalls.length, 1);
    final payload = api.createCalls.first;
    expect(
      payload.containsKey('stableCode'),
      isFalse,
      reason: 'DEC-01: the backend generates the item code',
    );
    expect(payload['categoryId'], 'cat-1');
    expect(payload['label'], 'Oil pressure test');
    expect(payload['standardSpec'], '');
    expect(payload['sampleData'], false);
    expect(payload['severityPolicy'], '{}');
    expect(payload['applicability'], '{}');
    expect(payload['reasonCodes'], const <String>[]);
    expect(payload['noteRequirement'], 'OPTIONAL');
    expect(payload['evidenceRequirement'], 'NONE');
    expect(payload['minPhotos'], 0);
    expect(payload['equipmentIds'], const <String>[]);
    expect(payload['guideImageId'], isNull);
    expect(payload['measurementUnit'], 'bar');
    expect(payload['sensorTool'], 'Pressure Tester');
    expect(payload['safetyCritical'], true);
    expect(payload['multiPoint'], true);
    expect(payload['maxTyreAgeYears'], isNull);
    expect(payload['allowFreeTextNote'], false);
    expect(payload['sortOrder'], 0);
    expect(api.publishCalls, isEmpty);
    expect(
      router.routeInformationProvider.value.uri.path,
      '/checklist/items/item-created/edit',
    );
  });

  testWidgets('create & publish calls createItem then publishItem', (
    tester,
  ) async {
    final api = _RecordingCreateApi();
    final router = await _pumpCreateRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    await _fillRequiredFields(tester);
    await _tapPublish(tester);
    await tester.pumpAndSettle();

    expect(api.createCalls.length, 1);
    expect(api.publishCalls, [(itemId: 'item-created', versionId: 'ver-1')]);
    expect(
      router.routeInformationProvider.value.uri.path,
      '/checklist/items/item-created/edit',
    );
  });

  testWidgets(
    'TRANSLATION_REVIEW_REQUIRED shows dialog and routes as draft without duplicate create',
    (tester) async {
      final api = _RecordingCreateApi(
        publishError: const AppFailure(
          statusCode: 409,
          code: 'TRANSLATION_REVIEW_REQUIRED',
          messageKey: 'dialog.translationIssues.body',
        ),
      );
      final router = await _pumpCreateRouter(
        tester,
        size: const Size(1440, 900),
        api: api,
      );

      await _fillRequiredFields(tester);
      await _tapPublish(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Translations need review'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(api.createCalls.length, 1);
      expect(api.publishCalls.length, 1);
      expect(
        router.routeInformationProvider.value.uri.path,
        '/checklist/items/item-created/edit',
      );
    },
  );

  testWidgets('publish failure routes to editor without duplicate create', (
    tester,
  ) async {
    final api = _RecordingCreateApi(publishError: StateError('publish err'));
    final router = await _pumpCreateRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    await _fillRequiredFields(tester);
    await _tapPublish(tester);
    await tester.pumpAndSettle();

    expect(api.createCalls.length, 1);
    expect(api.publishCalls.length, 1);
    expect(
      router.routeInformationProvider.value.uri.path,
      '/checklist/items/item-created/edit',
    );
  });

  testWidgets(
    'preset matrix: measurement shows in content, other presets keep it in Advanced',
    (tester) async {
      final api = _RecordingCreateApi();
      await _pumpCreateRouter(tester, size: const Size(1440, 900), api: api);

      Finder inContent(String key) => find.descendant(
        of: find.byKey(const Key('item-new-content-card')),
        matching: find.byKey(Key(key)),
      );
      Finder inAdvanced(String key) => find.descendant(
        of: find.byKey(const Key('item-new-advanced-card')),
        matching: find.byKey(Key(key)),
      );

      // Checklist default: measurement is reachable through Advanced only.
      expect(inContent('item-new-unit'), findsNothing);
      expect(inAdvanced('item-new-unit'), findsOneWidget);

      await tester.tap(find.byKey(const Key('item-new-preset-measurement')));
      await tester.pumpAndSettle();
      expect(inContent('item-new-unit'), findsOneWidget);
      expect(inContent('item-new-sensor'), findsOneWidget);
      expect(inAdvanced('item-new-unit'), findsNothing);

      await tester.tap(find.byKey(const Key('item-new-preset-visual')));
      await tester.pumpAndSettle();
      expect(inContent('item-new-unit'), findsNothing);
      // Visual collapses Advanced; the fields stay reachable by expanding it.
      expect(find.byKey(const Key('item-new-unit')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const Key('item-new-advanced-toggle')),
      );
      await tester.tap(find.byKey(const Key('item-new-advanced-toggle')));
      await tester.pumpAndSettle();
      expect(inAdvanced('item-new-unit'), findsOneWidget);
      expect(inAdvanced('item-new-sensor'), findsOneWidget);
      for (final section in const <String>[
        'item-new-advanced-behaviour',
        'item-new-advanced-measurement',
        'item-new-advanced-results',
        'item-new-advanced-metadata',
      ]) {
        expect(find.byKey(Key(section)), findsOneWidget, reason: section);
      }
      expect(find.byKey(const Key('item-new-preset-advanced')), findsNothing);

      await tester.tap(find.byKey(const Key('item-new-preset-functional')));
      await tester.pumpAndSettle();
      expect(inContent('item-new-unit'), findsNothing);
    },
  );

  testWidgets('each preset creates a valid item with its defaults', (
    tester,
  ) async {
    // The server-side allowed sets; a preset may only emit these values
    // (RESULT_OPTIONS / NOTE_REQUIREMENTS / EVIDENCE_REQUIREMENTS).
    const serverResultCodes = <String>{
      'NO_ISSUE_OBSERVED',
      'ATTENTION_RECOMMENDED',
      'DEFECT_FOUND',
      'NOT_CHECKED',
      'NOT_APPLICABLE',
      'COULD_NOT_VERIFY',
    };
    const serverEvidence = <String>{
      'NONE',
      'OPTIONAL',
      'REQUIRED',
      'REQUIRED_MIN_N',
    };
    const serverNote = <String>{'NONE', 'OPTIONAL', 'REQUIRED'};

    for (final preset in ItemPreset.values) {
      final api = _RecordingCreateApi();
      await _pumpCreateRouter(tester, size: const Size(1440, 900), api: api);
      await tester.tap(find.byKey(Key('item-new-preset-${preset.slug}')));
      await tester.pumpAndSettle();
      await _fillRequiredFields(tester);
      await tester.ensureVisible(find.byKey(const Key('item-create-draft')));
      await tester.tap(find.byKey(const Key('item-create-draft')));
      await tester.pumpAndSettle();

      expect(api.createCalls.length, 1, reason: preset.slug);
      final payload = api.createCalls.single;
      final defaults = preset.defaults;
      expect(
        payload['evidenceRequirement'],
        defaults.evidenceRequirement,
        reason: preset.slug,
      );
      expect(payload['minPhotos'], defaults.minPhotos, reason: preset.slug);
      expect(
        payload['noteRequirement'],
        defaults.noteRequirement,
        reason: preset.slug,
      );
      expect(payload['multiPoint'], defaults.multiPoint, reason: preset.slug);

      final options = (payload['resultOptions'] as List).cast<String>();
      expect(options, isNotEmpty, reason: preset.slug);
      expect(
        options.every(serverResultCodes.contains),
        isTrue,
        reason: '${preset.slug}: $options',
      );
      if (defaults.resultOptions.isNotEmpty) {
        expect(
          options.toSet(),
          defaults.resultOptions.toSet(),
          reason: preset.slug,
        );
      }
      expect(serverEvidence.contains(payload['evidenceRequirement']), isTrue);
      expect(serverNote.contains(payload['noteRequirement']), isTrue);
    }
  });

  testWidgets(
    'phone uses floating primary above dock, desktop uses header primary, RTL/200 clean',
    (tester) async {
      final api = _RecordingCreateApi();
      await _pumpCreateRouter(tester, size: const Size(390, 844), api: api);
      expect(find.text('New item'), findsOneWidget);
      expect(find.byType(ChecklistTabBar), findsNothing);
      expect(find.byType(PtFloatingAction), findsOneWidget);
      expect(
        tester.getRect(find.byType(PtFloatingAction)).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(const Key('pt-shell-dock'))).top,
        ),
      );
      expect(find.byKey(const Key('item-create-draft')), findsOneWidget);

      await _pumpCreateRouter(tester, size: const Size(1440, 900), api: api);
      expect(find.text('New item'), findsOneWidget);
      expect(find.byType(ChecklistTabBar), findsNothing);
      expect(find.byType(PtFloatingAction), findsNothing);
      expect(find.byKey(const Key('item-create-publish')), findsOneWidget);

      await pumpShot(
        tester,
        size: const Size(390, 844),
        locale: const Locale('ar'),
        textScale: 2.0,
        overrides: platformBaseOverrides(
          messages: itemCreateTestMessages,
          extra: [platformConfigApiProvider.overrideWithValue(api)],
        ),
        messages: itemCreateTestMessages,
        child: const ItemCreatePage(),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
