import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/localization/manual_translation_models.dart';
import 'package:platform_admin_app/src/features/master_library/item_edit_page.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';
import 'package:reference_data/reference_data.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'checklist_test.dart';
import 'item_create_test.dart';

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
  'alert.version.immutable':
      'This published version is immutable. Create a draft to edit.',
  'dialog.retire.confirm': 'Retire this checklist item?',
  'toast.item.published': 'Item published.',
  'toast.item.retired': 'Item retired.',
  'text.needsTranslation': 'Needs translation',
  'page.translationReview.title': 'Translations',
  'page.translationReview.subtitle':
      'Manage item translations in the translation review queue.',
  'page.translationReview.blocked.title': 'Translations need review',
  'page.translationReview.blocked.body':
      'Complete translations before publishing this item.',
  'page.translationReview.blocked.open': 'Open translation review',
  'validation.required': 'Required.',
  'empty.title': 'No draft available',
  'error.generic': 'Something went wrong.',
  'label.evidenceType.none': 'None',
  'filter.search': 'Search',
  'button.edit': 'Choose',
  'help.step.evidence': 'What the technician must capture for each result.',
  'field.evidence.requiredEvidenceType': 'Required evidence',
  'field.evidence.minPhotos': 'Minimum photos',
  'field.evidence.minVideos': 'Minimum videos',
  'field.evidence.minDuration': 'Min duration (s)',
  'field.evidence.maxDuration': 'Max duration (s)',
  'field.evidence.durationHelper': 'Video duration window in seconds (0-600)',
  'evidence.rules.invalidDuration':
      'Enter valid duration bounds (0-600 s, min <= max).',
  'evidence.rules.saveFailed': 'Could not save evidence rules.',
  'resultPass': 'Pass',
  'resultAttention': 'Attention',
  'resultDefect': 'Defect',
  'evidencePhoto': 'Photo',
  'evidenceVideo': 'Video',
  'evidenceDocument': 'Document',
  'help.step.issueOptions': 'Structured follow-up fields for findings.',
  'button.item.add': 'Add field',
  'button.measureBand.add': 'Add band',
  'field.issue.code': 'Field code',
  'field.issue.inputType': 'Input type',
  'field.issue.optionSet': 'Option set',
  'field.issue.decimalPlaces': 'Decimals',
  'field.issue.requiredForStatuses': 'Required for',
  'field.issue.allowMultiple': 'Allow multiple',
  'field.issue.dependsOn': 'Depends on field',
  'field.issue.dependsOnValue': 'Depends on value',
  'field.measure.min': 'Min',
  'field.measure.max': 'Max',
  'field.measure.direction': 'Direction',
  'help.step.measurements': 'Ranges that turn a measured value into a result.',
  'directionHigherIsBetter': 'Higher is better',
  'directionLowerIsBetter': 'Lower is better',
  'checklist.health.check.measurementBands': 'Measurement band continuity',
  'health.check.measurementBands.description':
      'Bands are contiguous and non-overlapping',
  'health.check.numericMeasurements.description':
      'Numeric items have measurement bands',
  'legacyUnitPickFromList': 'Legacy unit - pick one from the list',
  'checklist.templates.readinessReady': 'Ready to publish',
  'checklist.builder.publishBlockedTitle': 'Not ready to publish',
  'button.delete': 'Delete',
  'inputSelect': 'Select',
  'inputMultiSelect': 'Multi-select',
  'inputBoolean': 'Yes / No',
  'inputNumber': 'Number',
  'inputText': 'Text',
};

const List<ReferenceRecord> w4eInputTypeRecords = <ReferenceRecord>[
  ReferenceRecord(
    code: 'SELECT',
    labelKey: 'inputSelect',
    tone: 'neutral',
    order: 1,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'MULTI_SELECT',
    labelKey: 'inputMultiSelect',
    tone: 'neutral',
    order: 2,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'BOOLEAN',
    labelKey: 'inputBoolean',
    tone: 'neutral',
    order: 3,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'NUMBER',
    labelKey: 'inputNumber',
    tone: 'neutral',
    order: 4,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'TEXT',
    labelKey: 'inputText',
    tone: 'neutral',
    order: 5,
    selectable: true,
  ),
];

final List<OptionSet> w4eOptionSetsFixture = <OptionSet>[
  ...w4c1UnitOptionSetsFixture,
  OptionSet.fromJson(const <String, dynamic>{
    'id': 'os-sev',
    'code': 'SEVERITY_TIER',
    'name': 'Severity Tier',
    'status': 'ACTIVE',
    'sortOrder': 2,
    'kind': 'CHECKLIST',
    'values': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'sv-1',
        'code': 'MINOR',
        'label': 'Minor',
        'status': 'ACTIVE',
        'sortOrder': 1,
      },
      <String, dynamic>{
        'id': 'sv-2',
        'code': 'MODERATE',
        'label': 'Moderate',
        'status': 'ACTIVE',
        'sortOrder': 2,
      },
      <String, dynamic>{
        'id': 'sv-3',
        'code': 'CRITICAL',
        'label': 'Critical',
        'status': 'ACTIVE',
        'sortOrder': 3,
      },
    ],
  }),
];

final ItemConfig w4fBandsConfig = ItemConfig.fromJson(const <String, dynamic>{
  'metadata': <String, dynamic>{
    'itemId': 'item-1',
    'measurementUnit': 'bar',
    'sensorTool': 'Pressure Tester',
    'standardSpec': '2.5-4.5 bar / 3-5 mm',
    'safetyCritical': true,
    'multiPoint': false,
    'allowFreeTextNote': false,
    'sortOrder': 10,
  },
  'evidenceRules': <Map<String, dynamic>>[
    <String, dynamic>{
      'resultCode': 'DEFECT_FOUND',
      'minPhotos': 1,
      'minVideos': 0,
      'minNotesChars': 0,
      'requiredEvidenceType': 'PHOTO',
    },
  ],
  'issueFields': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'if-1',
      'fieldCode': 'SEVERITY',
      'label': 'Severity',
      'inputType': 'SELECT',
      'optionSetCode': 'SEVERITY_TIER',
      'unitSetCode': '',
      'required': true,
      'requiredForStatuses': <String>['DEFECT_FOUND'],
      'decimalPlaces': 0,
      'dependsOnFieldCode': '',
      'dependsOnValueCode': '',
      'allowMultiple': false,
      'allowFreeText': false,
      'sortOrder': 0,
      'allowedValues': <String>['MINOR', 'MODERATE', 'CRITICAL'],
    },
    <String, dynamic>{
      'id': 'if-2',
      'fieldCode': 'PAD_THICKNESS',
      'label': 'Pad thickness',
      'inputType': 'NUMBER',
      'optionSetCode': '',
      'unitSetCode': 'UNIT',
      'required': false,
      'requiredForStatuses': <String>[],
      'minValue': 1.0,
      'maxValue': 15.0,
      'decimalPlaces': 1,
      'dependsOnFieldCode': 'SEVERITY',
      'dependsOnValueCode': 'CRITICAL',
      'allowMultiple': false,
      'allowFreeText': false,
      'sortOrder': 1,
      'allowedValues': <String>[],
    },
  ],
  'measurementBands': <Map<String, dynamic>>[
    <String, dynamic>{
      'fieldCode': 'MEASUREMENT',
      'unitCode': 'bar',
      'direction': 'HIGHER_IS_BETTER',
      'minValue': 2.5,
      'maxValue': 4.5,
      'resultCode': 'PASS',
      'label': '2.5-4.5 bar',
      'sortOrder': 0,
    },
    <String, dynamic>{
      'fieldCode': 'PAD_THICKNESS',
      'unitCode': 'mm',
      'direction': 'HIGHER_IS_BETTER',
      'minValue': 3.0,
      'maxValue': 5.0,
      'resultCode': 'PASS',
      'label': '3-5 mm',
      'sortOrder': 1,
    },
  ],
});

ItemConfig bandsConfigWith(List<MeasurementBand> bands) => ItemConfig(
  metadata: w4fBandsConfig.metadata,
  evidenceRules: w4fBandsConfig.evidenceRules,
  issueFields: w4fBandsConfig.issueFields,
  measurementBands: bands,
);

MeasurementBand editBand({
  String field = 'MEASUREMENT',
  String unit = 'bar',
  double min = 0,
  double max = 1,
  int sort = 0,
}) => MeasurementBand(
  fieldCode: field,
  unitCode: unit,
  direction: 'HIGHER_IS_BETTER',
  minValue: min,
  maxValue: max,
  resultCode: 'PASS',
  sortOrder: sort,
);

final ItemConfig w4fGapBandsConfig = bandsConfigWith([
  editBand(min: 2.5, max: 4.5),
  editBand(min: 6, max: 8, sort: 1),
]);

final ItemConfig w4fInvalidBandsConfig = bandsConfigWith([
  editBand(min: 2.5, max: 4.5),
  editBand(min: 4, max: 6, sort: 1),
  editBand(field: 'PAD_THICKNESS', unit: 'mm', min: 2.55, max: 4.5, sort: 2),
]);

final ItemConfig w4eFieldsConfig = ItemConfig.fromJson(const <String, dynamic>{
  'metadata': <String, dynamic>{
    'itemId': 'item-1',
    'measurementUnit': 'bar',
    'sensorTool': 'Pressure Tester',
    'standardSpec': '2.5 - 4.5 bar at idle',
    'safetyCritical': true,
    'multiPoint': false,
    'allowFreeTextNote': false,
    'sortOrder': 10,
  },
  'evidenceRules': <Map<String, dynamic>>[],
  'issueFields': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'if-1',
      'fieldCode': 'SEVERITY',
      'label': 'Severity',
      'inputType': 'SELECT',
      'optionSetCode': 'SEVERITY_TIER',
      'unitSetCode': '',
      'required': true,
      'requiredForStatuses': <String>['DEFECT_FOUND'],
      'decimalPlaces': 0,
      'dependsOnFieldCode': '',
      'dependsOnValueCode': '',
      'allowMultiple': false,
      'allowFreeText': false,
      'sortOrder': 0,
      'allowedValues': <String>['MINOR', 'MODERATE', 'CRITICAL'],
    },
    <String, dynamic>{
      'id': 'if-2',
      'fieldCode': 'PAD_THICKNESS',
      'label': 'Pad thickness',
      'inputType': 'NUMBER',
      'optionSetCode': '',
      'unitSetCode': 'UNIT',
      'required': false,
      'requiredForStatuses': <String>[],
      'minValue': 1.0,
      'maxValue': 15.0,
      'decimalPlaces': 1,
      'dependsOnFieldCode': 'SEVERITY',
      'dependsOnValueCode': 'CRITICAL',
      'allowMultiple': false,
      'allowFreeText': false,
      'sortOrder': 1,
      'allowedValues': <String>[],
    },
  ],
  'measurementBands': <Map<String, dynamic>>[],
});

const List<ReferenceRecord> w4dResultRecords = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PASS',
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
];

const List<ReferenceRecord> w4dEvidenceTypeRecords = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PHOTO',
    labelKey: 'evidencePhoto',
    tone: 'neutral',
    order: 1,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'VIDEO',
    labelKey: 'evidenceVideo',
    tone: 'neutral',
    order: 2,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'DOCUMENT',
    labelKey: 'evidenceDocument',
    tone: 'neutral',
    order: 3,
    selectable: true,
  ),
];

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
        'rowVersion': 4,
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

final ItemConfig w4cConfig = ItemConfig.fromJson(const <String, dynamic>{
  'metadata': <String, dynamic>{
    'itemId': 'item-1',
    'measurementUnit': 'bar',
    'sensorTool': 'Pressure Tester',
    'standardSpec': '2.5 - 4.5 bar at idle',
    'safetyCritical': true,
    'multiPoint': false,
    'allowFreeTextNote': false,
    'sortOrder': 10,
    'guideImageId': 'guide-1',
  },
  'evidenceRules': <Map<String, dynamic>>[],
  'issueFields': <Map<String, dynamic>>[],
  'measurementBands': <Map<String, dynamic>>[],
});

final ItemConfig w4c1LegacyConfig = ItemConfig.fromJson(const <String, dynamic>{
  'metadata': <String, dynamic>{
    'itemId': 'item-1',
    'measurementUnit': 'psi_legacy',
    'sensorTool': 'Legacy Gauge',
    'standardSpec': '2.5 - 4.5 bar at idle',
    'safetyCritical': true,
    'multiPoint': false,
    'allowFreeTextNote': false,
    'sortOrder': 10,
    'guideImageId': '',
  },
  'evidenceRules': <Map<String, dynamic>>[],
  'issueFields': <Map<String, dynamic>>[],
  'measurementBands': <Map<String, dynamic>>[],
});

class _RecordingEditApi implements PlatformConfigApi {
  _RecordingEditApi({
    PlatformItemDetail? detail,
    ItemConfig? config,
    this.detailError,
    this.publishError,
    this.assembledError,
  }) : detail = detail ?? w4cDraftDetail,
       config = config ?? w4cConfig;

  PlatformItemDetail detail;
  final ItemConfig config;
  final Object? detailError;
  final Object? publishError;
  Object? assembledError;
  int nextRowVersion = 9;
  int detailCalls = 0;
  final List<Map<String, dynamic>> assembledCalls = [];
  final List<ItemMetadata> metadataCalls = [];
  final List<
    ({
      String itemId,
      String versionId,
      String lang,
      String label,
      String instruction,
    })
  >
  translationCalls = [];
  final List<String> createDraftCalls = [];
  final List<String> duplicateCalls = [];
  final List<({String itemId, String versionId})> publishCalls = [];
  final List<String> retireCalls = [];
  final List<List<EvidenceRule>> evidenceRulesCalls = [];
  final List<List<IssueField>> issueFieldsCalls = [];
  final List<List<MeasurementBand>> measurementBandsCalls = [];
  final List<
    ({
      String entityType,
      String entityId,
      String field,
      String lang,
      String text,
    })
  >
  contentWriteCalls = [];

  @override
  Future<ManualTranslationPage> contentUnits({
    required String lang,
    String? entityType,
    String filter = ManualTranslationFilter.all,
    String query = '',
    int page = 0,
    int size = 50,
  }) async {
    return ManualTranslationPage(
      lang: lang,
      total: 0,
      page: page,
      size: size,
      items: const <ManualTranslationUnit>[],
    );
  }

  @override
  Future<ManualTranslationUnit> writeContentTranslation({
    required String entityType,
    required String entityId,
    required String field,
    required String lang,
    required String text,
  }) async {
    contentWriteCalls.add((
      entityType: entityType,
      entityId: entityId,
      field: field,
      lang: lang,
      text: text,
    ));
    return ManualTranslationUnit(
      entityType: entityType,
      entityId: entityId,
      field: field,
      sourceText: '',
      text: text,
      status: 'REVIEWED',
      origin: 'AUTHORED',
    );
  }

  @override
  Future<List<PlatformCategory>> categories() async => w4aCategoriesFixture;

  @override
  Future<PlatformItemDetail> itemDetail(String id) async {
    detailCalls++;
    if (detailError != null) throw detailError!;
    return detail;
  }

  @override
  Future<ItemConfig> itemConfig(String itemId, String versionId) async =>
      config;

  @override
  Future<List<OptionSet>> optionSets() async => w4eOptionSetsFixture;

  @override
  Future<List<PlatformEquipment>> equipment() async => w4c1EquipmentFixture;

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
  Future<PlatformItemDetail> duplicateItem(String itemId) async {
    duplicateCalls.add(itemId);
    return PlatformItemDetail.fromJson(const <String, dynamic>{
      'item': <String, dynamic>{
        'id': 'item-copy',
        'stableCode': 'ENG-OIL-LEAK_COPY',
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
  Future<List<EvidenceRule>> replaceEvidenceRules(
    String itemId,
    String versionId,
    List<EvidenceRule> rules,
  ) async {
    evidenceRulesCalls.add(rules);
    return rules;
  }

  @override
  Future<List<IssueField>> replaceIssueFields(
    String itemId,
    String versionId,
    List<IssueField> fields,
  ) async {
    issueFieldsCalls.add(fields);
    return fields;
  }

  @override
  Future<List<MeasurementBand>> replaceMeasurementBands(
    String itemId,
    String versionId,
    List<MeasurementBand> bands,
  ) async {
    measurementBandsCalls.add(bands);
    return bands;
  }

  @override
  Future<AssembledSaveResult> saveAssembledItem(
    String itemId,
    String versionId,
    Map<String, dynamic> body,
  ) async {
    assembledCalls.add(body);
    if (assembledError != null) throw assembledError!;
    return AssembledSaveResult(config: config, rowVersion: nextRowVersion);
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
  bool emptyInputTypes = false,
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
            builder: (_, state) => inShell(
              '/checklist/items',
              ItemEditPage(
                itemId: state.pathParameters['id'] ?? '',
                stepSlug: state.uri.queryParameters['step'],
              ),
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
          enumsProvider('result').overrideWith((_) async => w4dResultRecords),
          enumsProvider('evidence-type')
              .overrideWith((_) async => w4dEvidenceTypeRecords),
          enumsProvider('input-type').overrideWith(
            (_) async => emptyInputTypes
                ? const <ReferenceRecord>[]
                : w4eInputTypeRecords,
          ),
        ],
      ),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(itemEditTestMessages),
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

  testWidgets(
    'basics and content save ONE assembled payload and keep the draft token',
    (tester) async {
      final api = _RecordingEditApi();
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: api,
        initialLocation: '/checklist/items/item-1/edit?step=basics',
      );

      expect(find.byKey(const Key('item-edit-toggle-freetext')), findsNothing);

      await tester.tap(find.byKey(const Key('item-unit-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('mm').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('item-tool-picker')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('item-tool-option-OLD_GAUGE')), findsNothing);
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('item-tool-search')),
          matching: find.byType(TextField),
        ),
        'OBD',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('item-tool-option-OBD_SCANNER')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('item-edit-primary')));
      await tester.pumpAndSettle();

      // One assembled call, not a per-section metadata write.
      expect(api.assembledCalls.length, 1);
      expect(api.metadataCalls, isEmpty);
      final first = api.assembledCalls.first;
      expect(first['expectedVersion'], 4);
      final meta = first['metadata'] as Map<String, dynamic>;
      expect(meta['measurementUnit'], 'mm');
      expect(meta['sensorTool'], 'OBD Scanner');
      expect(meta['standardSpec'], '2.5 - 4.5 bar at idle');
      expect(meta['safetyCritical'], true);
      expect(meta['allowFreeTextNote'], false);
      expect(meta['sortOrder'], 10);
      expect(meta['guideImageId'], isNull);
      // Every other step rides along from the loaded draft.
      expect(first['label'], 'Engine oil leak check');
      expect(
        first['instruction'],
        'Inspect valve cover, oil pan, and main seals.',
      );
      expect(first['evidenceRules'], isA<List<dynamic>>());
      expect(first['issueFields'], isA<List<dynamic>>());
      expect(first['measurementBands'], isA<List<dynamic>>());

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

      expect(api.translationCalls, isEmpty);
      expect(api.assembledCalls.length, 2);
      final second = api.assembledCalls.last;
      expect(second['label'], 'Updated oil check');
      // Same draft, and the token from the first response - not the stale 4.
      expect(second['expectedVersion'], 9);
    },
  );

  testWidgets('published version shows immutable banner and creates draft', (
    tester,
  ) async {
    final api = _RecordingEditApi(detail: w4cPublishedDetail);
    await _pumpEditRouter(tester, size: const Size(1440, 900), api: api);

    expect(find.byKey(const Key('item-edit-immutable-banner')), findsOneWidget);
    await tester.tap(find.byKey(const Key('item-edit-immutable-create-draft')));
    await tester.pumpAndSettle();

    expect(api.createDraftCalls, ['item-1']);
    expect(find.byKey(const Key('item-edit-immutable-banner')), findsNothing);
  });

  testWidgets('overflow duplicate opens the copied draft', (tester) async {
    final api = _RecordingEditApi();
    final router = await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
    );

    await tester.tap(find.byKey(const Key('item-edit-overflow')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('item-edit-duplicate')));
    await tester.pumpAndSettle();

    expect(api.duplicateCalls, <String>['item-1']);
    expect(
      router.routeInformationProvider.value.uri.path,
      '/checklist/items/item-copy/edit',
    );
  });

  testWidgets(
    'publish gate shows translation dialog on TRANSLATION_REVIEW_REQUIRED',
    (tester) async {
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
    },
  );

  testWidgets(
    'publish gate dialog lists every blocker with its own review link',
    (tester) async {
      final api = _RecordingEditApi(
        publishError: const ApiFailure(
          statusCode: 409,
          code: 'TRANSLATION_REVIEW_REQUIRED',
          messageKey: 'page.translationReview.blocked.body',
          errors: <Map<String, dynamic>>[
            <String, dynamic>{
              'entityType': 'ITEM',
              'entityId': 'iv-1',
              'field': 'label',
              'lang': 'ar',
              'reason': 'MISSING',
              'state': 'MISSING',
            },
            <String, dynamic>{
              'entityType': 'ITEM',
              'entityId': 'iv-1',
              'field': 'instruction',
              'lang': 'es',
              'reason': 'PENDING_REVIEW',
              'state': 'PENDING_REVIEW',
            },
            <String, dynamic>{
              'entityType': 'ISSUE_FIELD',
              'entityId': 'field-9',
              'field': 'label',
              'lang': 'fr',
              'reason': 'STALE',
              'state': 'STALE',
            },
          ],
        ),
      );
      final router = await _pumpEditRouter(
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

      expect(find.text('Translations need review'), findsOneWidget);
      expect(find.text('ITEM · iv-1 · label · ar'), findsOneWidget);
      expect(find.text('ITEM · iv-1 · instruction · es'), findsOneWidget);
      expect(find.text('ISSUE_FIELD · field-9 · label · fr'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        expect(
          find.byKey(ValueKey<String>('translation-issue-open-$i')),
          findsOneWidget,
        );
      }
      expect(
        find.byKey(const Key('translation-issues-open-review')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('translation-issue-open-1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('TRANSLATION_REVIEW'), findsOneWidget);
      final params = router.routeInformationProvider.value.uri.queryParameters;
      expect(params['lang'], 'es');
      expect(params['entity'], 'ITEM');
      expect(params['state'], 'PENDING_REVIEW');
    },
  );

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

  testWidgets('legacy unit/tool show warnings without guide image UI', (
    tester,
  ) async {
    final legacyApi = _RecordingEditApi(config: w4c1LegacyConfig);
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: legacyApi,
      initialLocation: '/checklist/items/item-1/edit?step=basics',
    );
    expect(find.byKey(const Key('item-legacy-unit-warning')), findsOneWidget);
    expect(find.byKey(const Key('item-legacy-tool-warning')), findsOneWidget);
    expect(find.text('Guide image'), findsNothing);
    expect(find.text('Guide image ID'), findsNothing);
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
        extra: [
          platformConfigApiProvider.overrideWithValue(okApi),
          enumsProvider('result').overrideWith((_) async => w4dResultRecords),
          enumsProvider('evidence-type')
              .overrideWith((_) async => w4dEvidenceTypeRecords),
          enumsProvider('input-type')
              .overrideWith((_) async => w4eInputTypeRecords),
        ],
      ),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'evidence'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'evidence rules render per result, update summary, validate duration, and save payload',
    (tester) async {
      final api = _RecordingEditApi();
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: api,
        initialLocation: '/checklist/items/item-1/edit?step=evidence',
      );

      expect(find.byKey(const Key('evidence-rule-card-PASS')), findsOneWidget);
      expect(
        find.byKey(const Key('evidence-rule-card-ATTENTION_RECOMMENDED')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('evidence-rule-card-DEFECT_FOUND')),
        findsOneWidget,
      );
      expect(find.text('Minimum notes (chars)'), findsNothing);

      // Check required evidence dropdown options: None / Photo / Video / Document
      await tester.tap(
        find.byKey(const Key('evidence-rule-type-DEFECT_FOUND')),
      );
      await tester.pumpAndSettle();
      expect(find.text('None'), findsWidgets);
      expect(find.text('Photo'), findsWidgets);
      expect(find.text('Video'), findsWidgets);
      expect(find.text('Document'), findsWidgets);
      await tester.tap(find.text('Video').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('evidence-photos-inc-DEFECT_FOUND')),
      );
      await tester.tap(
        find.byKey(const Key('evidence-photos-inc-DEFECT_FOUND')),
      );
      await tester.tap(
        find.byKey(const Key('evidence-videos-inc-DEFECT_FOUND')),
      );
      await tester.pumpAndSettle();

      // Invalid duration: min > max blocks save
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('evidence-min-duration-DEFECT_FOUND')),
          matching: find.byType(TextField),
        ),
        '40',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('evidence-max-duration-DEFECT_FOUND')),
          matching: find.byType(TextField),
        ),
        '10',
      );
      await tester.ensureVisible(find.byKey(const Key('item-edit-primary')));
      await tester.tap(find.byKey(const Key('item-edit-primary')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('evidence-rules-error')), findsOneWidget);
      expect(api.evidenceRulesCalls, isEmpty);

      // Valid duration: 5..30 s
      await tester.ensureVisible(
        find.byKey(const Key('evidence-min-duration-DEFECT_FOUND')),
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('evidence-min-duration-DEFECT_FOUND')),
          matching: find.byType(TextField),
        ),
        '5',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('evidence-max-duration-DEFECT_FOUND')),
          matching: find.byType(TextField),
        ),
        '30',
      );
      await tester.pumpAndSettle();

      expect(find.text('Defect: 2 photos + 1 video + 5–30 s'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('item-edit-primary')));
      await tester.tap(find.byKey(const Key('item-edit-primary')));
      await tester.pumpAndSettle();

      expect(api.evidenceRulesCalls, isEmpty);
      expect(api.assembledCalls.length, 1);
      final saved = (api.assembledCalls.first['evidenceRules'] as List<dynamic>)
          .map((e) => EvidenceRule.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(saved.length, 3);
      expect(saved.every((r) => r.minNotesChars == 0), isTrue);
      final defect = saved.firstWhere((r) => r.resultCode == 'DEFECT_FOUND');
      expect(defect.requiredEvidenceType, 'VIDEO');
      expect(defect.minPhotos, 2);
      expect(defect.minVideos, 1);
      expect(defect.minDurationSeconds, 5);
      expect(defect.maxDurationSeconds, 30);
    },
  );

  testWidgets(
    'issue field editor shows loading skeleton when input-type enums are empty',
    (tester) async {
      final api = _RecordingEditApi(config: w4eFieldsConfig);
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: api,
        initialLocation: '/checklist/items/item-1/edit?step=fields',
        emptyInputTypes: true,
      );

      // TAIL.1: with no served input-type records yet, the editor renders a
      // loading skeleton for the input-type field - never a hardcoded code
      // list, and never a crash on an empty dropdown.
      await tester.tap(find.byKey(const Key('issue-fields-add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('issue-field-editor-sheet')), findsOneWidget);
      expect(
        find.byKey(const Key('issue-field-input-type-loading')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('issue-field-input-type')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'issue fields add/edit/reorder/remove, type switches, validation, and exact payload',
    (tester) async {
      final api = _RecordingEditApi(config: w4eFieldsConfig);
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: api,
        initialLocation: '/checklist/items/item-1/edit?step=fields',
      );

      expect(find.byKey(const Key('issue-field-row-SEVERITY')), findsOneWidget);
      expect(
        find.byKey(const Key('issue-field-row-PAD_THICKNESS')),
        findsOneWidget,
      );
      expect(find.text('Allow free-text note'), findsNothing);

      // Reorder down on first item
      await tester.tap(find.byKey(const Key('issue-field-down-0')));
      await tester.pumpAndSettle();

      // Remove second item (was SEVERITY, now at index 1)
      await tester.tap(find.byKey(const Key('issue-field-remove-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('issue-field-row-SEVERITY')), findsNothing);

      // Add a new SELECT field via PtSheet
      await tester.tap(find.byKey(const Key('issue-fields-add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('issue-field-editor-sheet')), findsOneWidget);
      expect(find.text('Allow free-text note'), findsNothing);

      // Validation: missing label & option set blocks
      await tester.tap(find.byKey(const Key('issue-field-editor-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('issue-field-editor-sheet')), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('issue-field-label')),
          matching: find.byType(TextField),
        ),
        'Leak severity',
      );
      await tester.pumpAndSettle();
      expect(find.text('LEAK_SEVERITY'), findsOneWidget);

      await tester.tap(find.byKey(const Key('issue-field-option-set')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Severity Tier').last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('issue-field-allowed-values')),
        findsOneWidget,
      );
      expect(find.text('Critical'), findsWidgets);

      // Switch to NUMBER, validate min > max blocks, then switch back to SELECT
      await tester.tap(find.byKey(const Key('issue-field-input-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Number').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('issue-field-unit-set')), findsOneWidget);
      expect(find.byKey(const Key('issue-field-option-set')), findsNothing);

      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('issue-field-min')),
          matching: find.byType(TextField),
        ),
        '10',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('issue-field-max')),
          matching: find.byType(TextField),
        ),
        '5',
      );
      await tester.tap(find.byKey(const Key('issue-field-editor-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('issue-field-editor-sheet')), findsOneWidget);

      await tester.tap(find.byKey(const Key('issue-field-input-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('issue-field-editor-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('issue-field-editor-sheet')), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('item-edit-primary')));
      await tester.tap(find.byKey(const Key('item-edit-primary')));
      await tester.pumpAndSettle();

      expect(api.issueFieldsCalls, isEmpty);
      expect(api.assembledCalls.length, 1);
      final saved = (api.assembledCalls.first['issueFields'] as List<dynamic>)
          .map((e) => IssueField.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(saved.length, 2);
      expect(saved.every((f) => f.allowFreeText == false), isTrue);
      expect(saved[0].sortOrder, 0);
      expect(saved[1].fieldCode, 'LEAK_SEVERITY');
      expect(saved[1].optionSetCode, 'SEVERITY_TIER');
      expect(saved[1].allowedValues, ['MINOR', 'MODERATE', 'CRITICAL']);
      expect(saved[1].sortOrder, 1);

      // Phone uses floating "Add field" above dock
      await _pumpEditRouter(
        tester,
        size: const Size(390, 844),
        api: api,
        initialLocation: '/checklist/items/item-1/edit?step=fields',
      );
      expect(find.byKey(const Key('issue-fields-add')), findsOneWidget);
      expect(find.byType(PtFloatingAction), findsOneWidget);
    },
  );

  testWidgets('dependency summary resolves option label instead of raw code', (
    tester,
  ) async {
    final api = _RecordingEditApi(config: w4eFieldsConfig);
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=fields',
    );

    expect(find.text('Depends on field: Severity = Critical'), findsOneWidget);
    expect(find.textContaining('CRITICAL'), findsNothing);
  });

  testWidgets(
    'basics shows read-only derived standard or legacy standard note',
    (tester) async {
      final legacyApi = _RecordingEditApi(config: w4cConfig);
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: legacyApi,
        initialLocation: '/checklist/items/item-1/edit?step=basics',
      );

      expect(find.byKey(const Key('item-standard-spec-edit')), findsNothing);
      expect(
        find.byKey(const Key('item-edit-standard-readonly')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('item-edit-legacy-standard-note')),
        findsOneWidget,
      );
      expect(find.text('2.5 - 4.5 bar at idle'), findsOneWidget);

      final derivedApi = _RecordingEditApi(config: w4fBandsConfig);
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: derivedApi,
        initialLocation: '/checklist/items/item-1/edit?step=basics',
      );

      expect(
        find.byKey(const Key('item-edit-legacy-standard-note')),
        findsNothing,
      );
      expect(find.text('2.5-4.5 bar / 3-5 mm'), findsOneWidget);
    },
  );

  testWidgets(
    'measurement bands editor validates, derives labels, and writes standardSpec',
    (tester) async {
      final api = _RecordingEditApi(config: w4fBandsConfig);
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: api,
        initialLocation: '/checklist/items/item-1/edit?step=bands',
      );

      expect(find.byKey(const Key('band-row-0')), findsOneWidget);
      expect(find.byKey(const Key('band-row-1')), findsOneWidget);

      // Reorder band 1 up
      await tester.tap(find.byKey(const Key('band-up-1')));
      await tester.pumpAndSettle();

      // Remove band 1 (which was previously band 0)
      await tester.tap(find.byKey(const Key('band-remove-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('band-row-1')), findsNothing);

      // Add a band via sheet
      await tester.tap(find.byKey(const Key('measurement-bands-add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('band-editor-sheet')), findsOneWidget);

      // Only NUMBER fields + MEASUREMENT default are selectable (not SELECT SEVERITY)
      await tester.tap(find.byKey(const Key('band-field')));
      await tester.pumpAndSettle();
      expect(find.text('Pad thickness'), findsWidgets);
      expect(find.text('Severity'), findsNothing);
      await tester.tap(find.text('Measurement bands').last);
      await tester.pumpAndSettle();

      // Invalid min > max blocks save
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('band-min')),
          matching: find.byType(TextField),
        ),
        '5',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('band-max')),
          matching: find.byType(TextField),
        ),
        '2',
      );
      await tester.tap(find.byKey(const Key('band-editor-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('band-editor-sheet')), findsOneWidget);

      // Enter valid range and save
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('band-min')),
          matching: find.byType(TextField),
        ),
        '2.5',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('band-max')),
          matching: find.byType(TextField),
        ),
        '4.5',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('band-derived-label')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('band-editor-save')));
      await tester.tap(find.byKey(const Key('band-editor-save')));
      await tester.pumpAndSettle();
      expect(find.text('Required.'), findsNothing);
      expect(find.byKey(const Key('band-editor-overlap-error')), findsNothing);
      expect(find.byKey(const Key('band-editor-sheet')), findsNothing);

      // Save bands -> sends exact bands + updates standardSpec in metadata
      await tester.tap(find.byKey(const Key('item-edit-primary')));
      await tester.pumpAndSettle();

      expect(api.measurementBandsCalls, isEmpty);
      expect(api.metadataCalls, isEmpty);
      expect(api.assembledCalls.length, 1);
      final assembled = api.assembledCalls.first;
      final savedBands = (assembled['measurementBands'] as List<dynamic>)
          .map((e) => MeasurementBand.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(savedBands.length, 2);
      expect(savedBands[0].fieldCode, 'PAD_THICKNESS');
      expect(savedBands[0].label, '3-5 mm');
      expect(savedBands[1].fieldCode, 'MEASUREMENT');
      expect(savedBands[1].label, '2.5-4.5 bar');
      expect(
        (assembled['metadata'] as Map<String, dynamic>)['standardSpec'],
        '3-5 mm / 2.5-4.5 bar',
      );

      // Phone uses floating "Add band"
      await _pumpEditRouter(
        tester,
        size: const Size(390, 844),
        api: api,
        initialLocation: '/checklist/items/item-1/edit?step=bands',
      );
      expect(find.byKey(const Key('measurement-bands-add')), findsOneWidget);
      expect(find.text('Add band'), findsOneWidget);
      expect(find.byType(PtFloatingAction), findsOneWidget);
    },
  );

  testWidgets('band gap shows a warning but still saves', (tester) async {
    final api = _RecordingEditApi(config: w4fGapBandsConfig);
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=bands',
    );

    expect(find.byKey(const Key('measurement-bands-warnings')), findsOneWidget);
    expect(find.byKey(const Key('measurement-bands-errors')), findsNothing);
    expect(
      find.textContaining('Measurement band continuity: 4.5'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('measurement-bands-save')));
    await tester.pumpAndSettle();

    expect(api.measurementBandsCalls, isEmpty);
    expect(api.assembledCalls.length, 1);
    expect(
      (api.assembledCalls.first['measurementBands'] as List<dynamic>).length,
      2,
    );
  });

  testWidgets('band overlap and precision errors block the save', (
    tester,
  ) async {
    final api = _RecordingEditApi(config: w4fInvalidBandsConfig);
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=bands',
    );

    expect(find.byKey(const Key('measurement-bands-errors')), findsOneWidget);
    expect(find.byKey(const Key('band-issues-1')), findsOneWidget);
    expect(find.byKey(const Key('band-issues-2')), findsOneWidget);
    expect(find.textContaining('Decimals: 1'), findsWidgets);

    final save = tester.widget<PtButton>(
      find.byKey(const Key('measurement-bands-save')),
    );
    expect(save.onPressed, isNull);

    await tester.tap(find.byKey(const Key('item-edit-primary')));
    await tester.pumpAndSettle();
    expect(api.measurementBandsCalls, isEmpty);
    expect(api.assembledCalls, isEmpty);
  });

  testWidgets('band editor rejects equal bounds and excess precision', (
    tester,
  ) async {
    final api = _RecordingEditApi(config: w4fBandsConfig);
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=bands',
    );

    await tester.tap(find.byKey(const Key('band-edit-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('band-editor-sheet')), findsOneWidget);
    expect(find.text('Decimals: 3'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('band-min')),
        matching: find.byType(TextField),
      ),
      '4.5',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('band-max')),
        matching: find.byType(TextField),
      ),
      '4.5',
    );
    await tester.tap(find.byKey(const Key('band-editor-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('band-editor-sheet')), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('band-min')),
        matching: find.byType(TextField),
      ),
      '4.5001',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('band-max')),
        matching: find.byType(TextField),
      ),
      '6',
    );
    await tester.tap(find.byKey(const Key('band-editor-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('band-editor-sheet')), findsOneWidget);
    expect(find.text('Decimals: 3 (4)'), findsOneWidget);
  });

  testWidgets('band editor unit picker lists the served UNIT values', (
    tester,
  ) async {
    final api = _RecordingEditApi(config: w4fBandsConfig);
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=bands',
    );

    await tester.tap(find.byKey(const Key('band-edit-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('band-unit')));
    await tester.pumpAndSettle();
    expect(find.text('mm'), findsOneWidget);
    await tester.tap(find.text('mm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('band-editor-sheet')), findsNothing);
  });

  testWidgets('issue field decimals are validated and shown', (tester) async {
    final api = _RecordingEditApi(config: w4eFieldsConfig);
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=fields',
    );

    expect(
      find.byKey(const Key('issue-field-decimals-pill-PAD_THICKNESS')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('issue-field-edit-1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('issue-field-decimals')),
        matching: find.byType(TextField),
      ),
      '4',
    );
    await tester.tap(find.byKey(const Key('issue-field-editor-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('issue-field-editor-sheet')), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('issue-field-decimals')),
        matching: find.byType(TextField),
      ),
      '1',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('issue-field-min')),
        matching: find.byType(TextField),
      ),
      '5',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('issue-field-max')),
        matching: find.byType(TextField),
      ),
      '5',
    );
    await tester.tap(find.byKey(const Key('issue-field-editor-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('issue-field-editor-sheet')), findsOneWidget);
  });

  testWidgets(
    'review step shows counts, derived standard, translations, and readiness',
    (tester) async {
      final api = _RecordingEditApi(config: w4fBandsConfig);
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: api,
        initialLocation: '/checklist/items/item-1/edit?step=review',
      );

      expect(
        find.byKey(const Key('item-edit-review-standard')),
        findsOneWidget,
      );
      expect(find.text('2.5-4.5 bar / 3-5 mm'), findsOneWidget);
      expect(
        find.byKey(const Key('item-edit-review-translations-status')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('item-edit-review-readiness')),
        findsOneWidget,
      );
      expect(find.text('Ready to publish'), findsNothing);
      expect(find.text('Needs translation'), findsNWidgets(2));
      expect(find.text('Open translation review'), findsOneWidget);
      final publishButton = tester.widget<PtButton>(
        find.byKey(const Key('item-edit-primary')),
      );
      expect(publishButton.onPressed, isNotNull);

      final translatedDetail = PlatformItemDetail.fromJson(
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
              'translations': <String, dynamic>{
                'label': <String, dynamic>{
                  'en': 'Engine oil leak check',
                  'ar': 'فحص تسرب زيت المحرك',
                },
              },
            },
          ],
        },
      );
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: _RecordingEditApi(
          detail: translatedDetail,
          config: w4fBandsConfig,
        ),
        initialLocation: '/checklist/items/item-1/edit?step=review',
      );
      expect(find.text('Ready to publish'), findsNWidgets(2));
    },
  );

  testWidgets(
    'content step exposes inline language tabs with per-field state',
    (tester) async {
      final api = _RecordingEditApi();
      await _pumpEditRouter(
        tester,
        size: const Size(1440, 900),
        api: api,
        initialLocation: '/checklist/items/item-1/edit?step=content',
      );

      expect(
        find.byKey(const Key('item-edit-translation-tabs')),
        findsOneWidget,
      );
      expect(find.text('العربية'), findsOneWidget);
      expect(find.text('Español'), findsOneWidget);
      expect(find.text('Français'), findsOneWidget);

      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('inline-translation-panel-ar')),
        findsOneWidget,
      );
      expect(find.text('Not translated yet'), findsWidgets);
      expect(
        Directionality.of(
          tester.element(
            find.byKey(const Key('inline-translation-input-ar-label')),
          ),
        ),
        TextDirection.rtl,
      );

      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('inline-translation-input-ar-label')),
          matching: find.byType(TextField),
        ),
        'فحص تسرب الزيت',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('inline-translation-save-ar-label')),
      );
      await tester.pumpAndSettle();

      expect(api.contentWriteCalls.length, 1);
      expect(api.contentWriteCalls.first.entityType, 'ITEM');
      expect(api.contentWriteCalls.first.entityId, 'iv-1');
      expect(api.contentWriteCalls.first.field, 'label');
      expect(api.contentWriteCalls.first.lang, 'ar');
      expect(api.contentWriteCalls.first.text, 'فحص تسرب الزيت');
      expect(find.text('Reviewed'), findsWidgets);
    },
  );

  testWidgets('assembled save carries every step in one call', (tester) async {
    final api = _RecordingEditApi(config: w4fBandsConfig);
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=basics',
    );

    await tester.tap(find.byKey(const Key('item-unit-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('mm').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('item-edit-primary')));
    await tester.pumpAndSettle();

    expect(api.assembledCalls.length, 1);
    expect(api.metadataCalls, isEmpty);
    expect(api.evidenceRulesCalls, isEmpty);
    expect(api.issueFieldsCalls, isEmpty);
    expect(api.measurementBandsCalls, isEmpty);
    final body = api.assembledCalls.single;
    expect((body['metadata'] as Map<String, dynamic>)['measurementUnit'], 'mm');
    expect(body['label'], 'Engine oil leak check');
    expect((body['evidenceRules'] as List<dynamic>).length, 1);
    expect((body['issueFields'] as List<dynamic>).length, 2);
    expect((body['measurementBands'] as List<dynamic>).length, 2);
  });

  testWidgets('stale draft save shows conflict and reloads on refresh', (
    tester,
  ) async {
    final api = _RecordingEditApi(
      assembledError: const ApiFailure(
        statusCode: 409,
        code: 'VERSION_CONFLICT',
        messageKey: 'error.versionConflict',
      ),
    );
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=basics',
    );

    expect(find.byKey(const Key('item-edit-conflict-banner')), findsNothing);
    await tester.tap(find.byKey(const Key('item-edit-primary')));
    await tester.pumpAndSettle();

    expect(api.assembledCalls.length, 1);
    expect(find.byKey(const Key('item-edit-conflict-banner')), findsOneWidget);

    final before = api.detailCalls;
    await tester.tap(find.byKey(const Key('item-edit-conflict-refresh')));
    await tester.pumpAndSettle();
    expect(api.detailCalls, greaterThan(before));
    expect(find.byKey(const Key('item-edit-conflict-banner')), findsNothing);
  });

  testWidgets('a failed save keeps the edits and the retry saves them', (
    tester,
  ) async {
    final api = _RecordingEditApi(
      config: w4fBandsConfig,
      assembledError: const ApiFailure(
        statusCode: 500,
        code: 'INTERNAL_ERROR',
        messageKey: 'error.unexpected',
      ),
    );
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=basics',
    );

    await tester.tap(find.byKey(const Key('item-unit-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('mm').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('item-edit-primary')));
    await tester.pumpAndSettle();
    expect(api.assembledCalls.length, 1);

    // The interruption keeps the form as it was: the chosen unit is still
    // selected and nothing was silently reset, so a retry can save it.
    expect(find.text('mm'), findsWidgets);

    api.assembledError = null;
    await tester.tap(find.byKey(const Key('item-edit-primary')));
    await tester.pumpAndSettle();
    expect(api.assembledCalls.length, 2);
    expect(
      (api.assembledCalls.last['metadata']
          as Map<String, dynamic>)['measurementUnit'],
      'mm',
    );
  });

  testWidgets('server field issues map back to their owning steps', (
    tester,
  ) async {
    final api = _RecordingEditApi(
      config: w4fBandsConfig,
      assembledError: const ApiFailure(
        statusCode: 422,
        code: 'ITEM_DRAFT_INVALID',
        messageKey: 'error.validation.failed',
        errors: <Map<String, dynamic>>[
          <String, dynamic>{
            'field': 'measurementBands.0.minValue',
            'code': 'MEASUREMENT_RANGE',
            'messageKey': 'error.measurementBands.invalid',
          },
          <String, dynamic>{
            'field': 'source.label',
            'code': 'LABEL_REQUIRED',
            'messageKey': 'validation.required',
          },
          <String, dynamic>{
            'field': 'issueFields.SEVERITY.optionSetCode',
            'code': 'OPTION_SET_REQUIRED',
            'messageKey': 'error.issueFields.invalid',
          },
        ],
      ),
    );
    await _pumpEditRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/items/item-1/edit?step=basics',
    );

    await tester.tap(find.byKey(const Key('item-edit-primary')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-edit-field-issues')), findsOneWidget);
    expect(find.byKey(const Key('item-edit-issue-step-bands')), findsOneWidget);
    expect(
      find.byKey(const Key('item-edit-issue-step-content')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('item-edit-issue-step-fields')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('item-edit-issue-step-basics')), findsNothing);

    await tester.tap(find.byKey(const Key('item-edit-issue-step-bands')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('band-row-0')), findsOneWidget);
  });
}
