import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/localization/manual_translation_models.dart';
import 'package:platform_admin_app/src/features/localization/inline_translation_models.dart';
import 'package:platform_admin_app/src/features/localization/inline_translation_tabs.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_models.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

/// English copy for every key the inline tabs resolve.
final Map<String, String> _messages = <String, String>{
  'manualTranslations.translation': 'Translation',
  'manualTranslations.hint.missing': 'Not translated yet',
  'manualTranslations.status.draft': 'Draft',
  'manualTranslations.toast.saved': 'Translation saved.',
  'page.translationReview.filter.pending': 'Pending review',
  'page.translationReview.filter.reviewed': 'Reviewed',
  'page.translationReview.filter.stale': 'Stale',
  'page.translationReview.blocked.generate': 'Generate',
  'page.translationReview.blocked.generatedPending':
      'Generated - pending review',
  'page.translationReview.blocked.alreadyApproved': 'Already approved.',
  'page.translationReview.blocked.providerDown':
      'Translation service unavailable.',
  'page.translationReview.action.approve': 'Approve',
  'page.translationReview.action.reject': 'Reject',
  'button.save': 'Save',
  'state.error': 'Something went wrong.',
};

class _RecordingTranslationApi implements PlatformConfigApi {
  _RecordingTranslationApi({this.units = const <ManualTranslationUnit>[]});

  final List<ManualTranslationUnit> units;
  final List<({String entityType, String entityId, String field, String lang})>
  generateCalls = [];
  final List<
    ({
      String entityType,
      String entityId,
      String field,
      String lang,
      String text,
    })
  >
  writeCalls = [];
  final List<
    ({
      String entityType,
      String entityId,
      String field,
      String lang,
      String action,
    })
  >
  reviewCalls = [];

  @override
  Future<ManualTranslationPage> contentUnits({
    required String lang,
    String? entityType,
    String filter = ManualTranslationFilter.all,
    String query = '',
    int page = 0,
    int size = 50,
  }) async {
    final matches = units
        .where(
          (unit) =>
              (entityType == null || unit.entityType == entityType) &&
              (query.trim().isEmpty ||
                  unit.sourceText.toLowerCase().contains(
                    query.trim().toLowerCase(),
                  )),
        )
        .toList(growable: false);
    return ManualTranslationPage(
      lang: lang,
      total: matches.length,
      page: page,
      size: size,
      items: matches,
    );
  }

  @override
  Future<ManualTranslationUnit> generateContentTranslation({
    required String entityType,
    required String entityId,
    required String field,
    required String lang,
  }) async {
    generateCalls.add((
      entityType: entityType,
      entityId: entityId,
      field: field,
      lang: lang,
    ));
    return ManualTranslationUnit(
      entityType: entityType,
      entityId: entityId,
      field: field,
      sourceText: 'Engine oil leak check',
      text: 'ترجمة آلية',
      status: ContentTranslationState.pendingReview,
      origin: 'MACHINE',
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
    writeCalls.add((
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
      sourceText: 'Engine oil leak check',
      text: text,
      status: ContentTranslationState.reviewed,
      origin: 'AUTHORED',
    );
  }

  @override
  Future<TranslationReviewItem> reviewContent({
    required String entityType,
    required String entityId,
    required String field,
    required String lang,
    required String action,
    String? body,
    String? note,
  }) async {
    reviewCalls.add((
      entityType: entityType,
      entityId: entityId,
      field: field,
      lang: lang,
      action: action,
    ));
    return TranslationReviewItem.fromJson(<String, dynamic>{
      'entityType': entityType,
      'entityId': entityId,
      'field': field,
      'lang': lang,
      'body': 'ترجمة',
      'origin': 'MACHINE',
      'status': action == TranslationReviewAction.approve
          ? ContentTranslationState.reviewed
          : ContentTranslationState.stale,
      'provider': 'GEMINI',
      'sourceText': 'Engine oil leak check',
      'safetyCritical': false,
      'reviewNote': '',
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<void> _pump(
  WidgetTester tester, {
  required _RecordingTranslationApi api,
  required Widget child,
}) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        platformConfigApiProvider.overrideWithValue(api),
        uiStringsProvider.overrideWithValue(
          UiStrings.fromRemoteEnglish(_messages),
        ),
      ],
      child: MaterialApp(
        theme: platformTheme(),
        locale: const Locale('en'),
        supportedLocales: const <Locale>[
          Locale('en'),
          Locale('ar'),
          Locale('es'),
          Locale('fr'),
        ],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _tabs({String? entityId = 'iv-1'}) => InlineTranslationTabs(
  entityType: 'ITEM',
  entityId: entityId,
  fields: const <TranslationFieldSpec>[
    TranslationFieldSpec(
      field: 'label',
      label: 'Label',
      sourceText: 'Engine oil leak check',
    ),
    TranslationFieldSpec(
      field: 'instruction',
      label: 'Instruction',
      sourceText: 'Inspect the valve cover',
      multiline: true,
    ),
  ],
  initialTranslations: const <String, Map<String, String>>{
    'label': <String, String>{'ar': 'فحص تسرب زيت المحرك'},
  },
  sourceContent: const Text('SOURCE_FORM'),
);

ManualTranslationUnit _unit(String field, String status, String text) =>
    ManualTranslationUnit(
      entityType: 'ITEM',
      entityId: 'iv-1',
      field: field,
      sourceText: field == 'label'
          ? 'Engine oil leak check'
          : 'Inspect the valve cover',
      text: text,
      status: status,
      origin: 'MACHINE',
    );

void main() {
  testWidgets('renders the source tab plus every bundled language', (
    tester,
  ) async {
    await _pump(tester, api: _RecordingTranslationApi(), child: _tabs());

    expect(find.byKey(const Key('inline-translation-tab-bar')), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);
    expect(find.text('Español'), findsOneWidget);
    expect(find.text('Français'), findsOneWidget);
    expect(find.text('SOURCE_FORM'), findsOneWidget);
  });

  testWidgets('creating has no server actions and collects text only', (
    tester,
  ) async {
    final api = _RecordingTranslationApi();
    await _pump(tester, api: api, child: _tabs(entityId: null));

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('inline-translation-panel-ar')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('inline-translation-generate-ar-label')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('inline-translation-save-ar-label')),
      findsNothing,
    );
    expect(api.generateCalls, isEmpty);
  });

  testWidgets('missing badge when the language has no stored row', (
    tester,
  ) async {
    await _pump(tester, api: _RecordingTranslationApi(), child: _tabs());

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    // The prefilled label has text but no stored row yet -> Draft; the
    // untouched instruction is missing.
    expect(find.text('Not translated yet'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
  });

  testWidgets('pending review and reviewed badges per field', (tester) async {
    await _pump(
      tester,
      api: _RecordingTranslationApi(
        units: <ManualTranslationUnit>[
          _unit('label', ContentTranslationState.pendingReview, 'فحص'),
          _unit('instruction', ContentTranslationState.reviewed, 'افحص'),
        ],
      ),
      child: _tabs(),
    );

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(find.text('Pending review'), findsOneWidget);
    expect(find.text('Reviewed'), findsOneWidget);
  });

  testWidgets('stale badge for outdated rows', (tester) async {
    await _pump(
      tester,
      api: _RecordingTranslationApi(
        units: <ManualTranslationUnit>[
          _unit('label', ContentTranslationState.stale, 'فحص قديم'),
        ],
      ),
      child: _tabs(),
    );

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(find.text('Stale'), findsOneWidget);
  });

  testWidgets(
    'auto-translate calls the generate endpoint and stores the draft',
    (tester) async {
      final api = _RecordingTranslationApi();
      await _pump(tester, api: api, child: _tabs());

      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('inline-translation-generate-ar-label')),
      );
      await tester.pumpAndSettle();

      expect(api.generateCalls.length, 1);
      expect(api.generateCalls.first.entityType, 'ITEM');
      expect(api.generateCalls.first.entityId, 'iv-1');
      expect(api.generateCalls.first.field, 'label');
      expect(api.generateCalls.first.lang, 'ar');
      expect(find.text('Pending review'), findsWidgets);
      expect(find.text('ترجمة آلية'), findsWidgets);
    },
  );

  testWidgets('save writes the edited translation through the content API', (
    tester,
  ) async {
    final api = _RecordingTranslationApi();
    await _pump(tester, api: api, child: _tabs());

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('inline-translation-input-ar-label')),
        matching: find.byType(TextField),
      ),
      'فحص جديد',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inline-translation-save-ar-label')));
    await tester.pumpAndSettle();

    expect(api.writeCalls.length, 1);
    expect(api.writeCalls.first.lang, 'ar');
    expect(api.writeCalls.first.field, 'label');
    expect(api.writeCalls.first.text, 'فحص جديد');
    expect(find.text('Reviewed'), findsWidgets);
  });

  testWidgets('review actions appear only for pending or stale rows', (
    tester,
  ) async {
    final api = _RecordingTranslationApi(
      units: <ManualTranslationUnit>[
        _unit('label', ContentTranslationState.pendingReview, 'فحص'),
        _unit('instruction', ContentTranslationState.reviewed, 'افحص'),
      ],
    );
    await _pump(tester, api: api, child: _tabs());

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('inline-translation-approve-ar-label')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('inline-translation-reject-ar-label')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('inline-translation-approve-ar-instruction')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const Key('inline-translation-approve-ar-label')),
    );
    await tester.pumpAndSettle();
    expect(api.reviewCalls.length, 1);
    expect(api.reviewCalls.first.action, TranslationReviewAction.approve);
  });

  testWidgets('Arabic tab input renders right-to-left', (tester) async {
    await _pump(tester, api: _RecordingTranslationApi(), child: _tabs());

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    final input = find.byKey(const Key('inline-translation-input-ar-label'));
    expect(input, findsOneWidget);
    expect(Directionality.of(tester.element(input)), TextDirection.rtl);

    await tester.tap(find.text('Español'));
    await tester.pumpAndSettle();
    final spanish = find.byKey(const Key('inline-translation-input-es-label'));
    expect(Directionality.of(tester.element(spanish)), TextDirection.ltr);
  });
}
