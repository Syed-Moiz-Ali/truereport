import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/languages/languages_page.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import '../support/live_region_probe.dart';
import '../support/overrides.dart';
import '../support/shot.dart';

final Map<String, String> w7aTestMessages = <String, String>{
  ...platformShellMessages,
  'section.languages.coverage': 'Languages',
  'page.languages.coverage': 'Translation coverage',
  'languagesOpenReviewDesk': 'Open review desk',
  'languages.add.button': 'Add language',
  'languages.add.search': 'Search languages',
  'languages.add.searchHint': 'Type a language name or code',
  'languages.add.searchEmpty': 'No languages match your search.',
  'languages.add.submit': 'Add language',
  'languages.add.toast.ready':
      'Language ready. Add translations to complete setup.',
  'languages.add.error.exists': 'This language is already live. Open it from the list to manage its translations.',
  'languages.sourceLanguage': 'Source language for content translations.',
  'page.languages.sourceDefault': 'Source',
  'page.languages.card.interfaceText': 'Interface text',
  'page.languages.card.content': 'Content',
  'page.languages.apps.open': 'App coverage',
  'page.languages.apps.title': 'Interface text by app',
  'page.languages.apps.count': '{translated} of {total}',
  'page.languages.app.common': 'Shared',
  'page.languages.app.platformAdmin': 'Admin console',
  'page.languages.app.workshopAdmin': 'Workshop admin',
  'page.languages.app.technician': 'Technician app',
  'page.languages.apps.noCatalog':
      'No catalog yet — this app falls back to English',
  'languages.retire.action': 'Retire language',
  'languages.retire.title': 'Retire this language?',
  'languages.retire.body': 'Translations and reports are kept. The language is hidden from selection and can be added again later.',
  'languages.retire.confirm': 'Retire language',
  'languages.retire.toast': 'Language retired.',
  'languages.card.noContent':
      'No content translations yet. Use Content review to generate them.',
  'label.direction.ltr': 'LTR',
  'label.direction.rtl': 'RTL',
  'status.language.live': 'Live',
  'status.language.translating': 'Translating',
  'status.language.review': 'In review',
  'status.language.draft': 'Draft',
  'status.language.retired': 'Retired',
  'languagesCountOne': '{count} language',
  'languagesCountMany': '{count} languages',
  'languagesLiveCount': '{count} live',
  'languagesTranslatingCount': '{count} translating',
  'languagesOverallReadiness': 'Overall readiness',
  'languagesBlockersLabel': 'Blockers',
  'languagesMoreBlockers': '+{count} more',
  'languagesContentDetails': 'Details',
  'languagesAddSubmitNamed': 'Add {language}',
  'languagesCoverageDetails': 'Coverage details',
  'languagesReviewAction': 'Review translations',
  'languagesEmptyTargetTitle': 'No target languages yet',
  'languagesEmptyTargetBody': 'Add a language from the catalog to start translating UI messages and content.',
  'state.error': 'Something went wrong',
  'status.unhealthy': 'Issues found',
  'button.retry': 'Retry',
  'button.close': 'Close',
  'button.cancel': 'Cancel',
};

final List<PlatformLanguage> w7aLanguagesFixture = <PlatformLanguage>[
  PlatformLanguage.fromJson(const <String, dynamic>{
    'code': 'en',
    'nativeName': 'English',
    'direction': 'LTR',
    'status': 'LIVE',
    'active': true,
    'isDefault': true,
    'sortOrder': 0,
  }),
  PlatformLanguage.fromJson(const <String, dynamic>{
    'code': 'ar',
    'nativeName': 'العربية',
    'direction': 'RTL',
    'status': 'LIVE',
    'active': true,
    'isDefault': false,
    'sortOrder': 1,
  }),
  PlatformLanguage.fromJson(const <String, dynamic>{
    'code': 'es',
    'nativeName': 'Español',
    'direction': 'LTR',
    'status': 'TRANSLATING',
    'active': true,
    'isDefault': false,
    'sortOrder': 2,
  }),
];

final Map<String, LanguageReadiness> w7aReadinessFixture =
    <String, LanguageReadiness>{
      'ar': LanguageReadiness.fromJson(const <String, dynamic>{
        'language': 'ar',
        'status': 'LIVE',
        'nativeName': 'العربية',
        'direction': 'RTL',
        'isDefault': false,
        'readinessPercent': 96,
        'uiMessages': <String, dynamic>{
          'total': 420,
          'approved': 408,
          'missing': 12,
          'changed': 0,
        },
        'content': <String, dynamic>{
          'items': <String, dynamic>{'total': 120, 'approved': 115},
          'categories': <String, dynamic>{'total': 18, 'approved': 18},
        },
        'blockers': <Map<String, dynamic>>[
          {
            'code': 'UI_MISSING',
            'tab': 'ui',
            'count': 12,
            'message': '12 UI messages missing',
          },
          {
            'code': 'ITEM_MISSING',
            'tab': 'items',
            'count': 5,
            'message': '5 checklist items untranslated',
          },
          {
            'code': 'REVIEW_PENDING',
            'tab': 'review',
            'count': 2,
            'message': '2 items awaiting approval',
          },
        ],
      }),
      'es': LanguageReadiness.fromJson(const <String, dynamic>{
        'language': 'es',
        'status': 'TRANSLATING',
        'nativeName': 'Español',
        'direction': 'LTR',
        'isDefault': false,
        'readinessPercent': 100,
        'uiMessages': <String, dynamic>{
          'total': 420,
          'approved': 420,
          'missing': 0,
          'changed': 0,
        },
        'content': <String, dynamic>{
          'items': <String, dynamic>{'total': 120, 'approved': 120},
        },
        'blockers': <Map<String, dynamic>>[],
      }),
    };

final List<AppCoverageRow> w7aAppCoverageFixture = <AppCoverageRow>[
  const AppCoverageRow(
    app: 'platform_admin',
    translated: 180,
    total: 185,
    catalog: true,
  ),
  const AppCoverageRow(
    app: 'workshop_admin',
    translated: 140,
    total: 140,
    catalog: true,
  ),
  const AppCoverageRow(
    app: 'technician',
    translated: 88,
    total: 95,
    catalog: false,
  ),
];

final List<LanguageCatalogEntry> w7aCatalogFixture = <LanguageCatalogEntry>[
  LanguageCatalogEntry.fromJson(const <String, dynamic>{
    'code': 'fr',
    'name': 'French',
    'nativeName': 'Français',
    'direction': 'LTR',
    'added': false,
  }),
  LanguageCatalogEntry.fromJson(const <String, dynamic>{
    'code': 'de',
    'name': 'German',
    'nativeName': 'Deutsch',
    'direction': 'LTR',
    'added': false,
  }),
  LanguageCatalogEntry.fromJson(const <String, dynamic>{
    'code': 'ar',
    'name': 'Arabic',
    'nativeName': 'العربية',
    'direction': 'RTL',
    'added': true,
  }),
];

class RecordingLanguagesApi implements PlatformConfigApi {
  RecordingLanguagesApi({this.createError});

  final Object? createError;

  final List<({String code, String nativeName, String direction})> createCalls =
      [];
  final List<String> retireCalls = [];
  int catalogCalls = 0;
  int catalogFailuresRemaining = 0;

  @override
  Future<List<LanguageCatalogEntry>> languageCatalog() async {
    catalogCalls++;
    if (catalogFailuresRemaining > 0) {
      catalogFailuresRemaining--;
      throw StateError('offline');
    }
    return w7aCatalogFixture;
  }

  @override
  Future<PlatformLanguage> createLanguage({
    required String code,
    required String nativeName,
    required String direction,
  }) async {
    createCalls.add((code: code, nativeName: nativeName, direction: direction));
    if (createError != null) throw createError!;
    return PlatformLanguage.fromJson(<String, dynamic>{
      'code': code,
      'nativeName': nativeName,
      'direction': direction,
      'status': 'TRANSLATING',
      'active': true,
      'isDefault': false,
    });
  }

  @override
  Future<PlatformLanguage> retireLanguage(String code) async {
    retireCalls.add(code);
    return PlatformLanguage.fromJson(<String, dynamic>{
      'code': code,
      'nativeName': code,
      'direction': 'LTR',
      'status': 'RETIRED',
      'active': false,
      'isDefault': false,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

List<Override> w7aOverrides({
  RecordingLanguagesApi? api,
  List<PlatformLanguage>? languages,
  Map<String, LanguageReadiness>? readinessMap,
  List<AppCoverageRow>? appCoverage,
  List<LanguageCatalogEntry>? catalog,
  Override? readinessOverride,
}) {
  final effectiveApi = api ?? RecordingLanguagesApi();
  final effectiveReadiness = readinessMap ?? w7aReadinessFixture;
  return platformBaseOverrides(
    messages: w7aTestMessages,
    extra: <Override>[
      platformConfigApiProvider.overrideWithValue(effectiveApi),
      platformLanguagesProvider.overrideWith(
        (ref) async => languages ?? w7aLanguagesFixture,
      ),
      languageCatalogProvider.overrideWith(
        (ref) async => catalog ?? effectiveApi.languageCatalog(),
      ),
      translationCoverageProvider.overrideWith(
        (ref) async => fixtureTranslationCoverage,
      ),
      readinessOverride ??
          readinessProvider.overrideWith((ref, code) async {
            return effectiveReadiness[code] ??
                LanguageReadiness.fromJson(<String, dynamic>{'language': code});
          }),
      appCoverageProvider.overrideWith(
        (ref, code) async => appCoverage ?? w7aAppCoverageFixture,
      ),
    ],
  );
}

Future<String> _pumpWithRouter(
  WidgetTester tester, {
  required Size size,
  required List<Override> overrides,
  void Function(String)? onRoute,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  var lastLocation = '/profile/languages';
  final router = GoRouter(
    initialLocation: '/profile/languages',
    routes: [
      GoRoute(
        path: '/profile/languages',
        builder: (context, state) => const LanguagesPage(),
      ),
      GoRoute(
        path: '/configuration/translations',
        builder: (context, state) {
          lastLocation = state.uri.toString();
          onRoute?.call(lastLocation);
          return Scaffold(body: Text('TARGET: $lastLocation'));
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(w7aTestMessages),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: platformTheme(),
          routerConfig: router,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return lastLocation;
}

void main() {
  testWidgets(
    'cards render readiness, coverage, blockers +N, source has no retire, and only Add is primary',
    (tester) async {
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        messages: w7aTestMessages,
        overrides: w7aOverrides(),
        child: const LanguagesPage(),
      );

      expect(find.text('Languages'), findsWidgets);
      expect(find.text('3 languages · 2 live · 1 translating'), findsOneWidget);
      expect(find.text('98%'), findsOneWidget); // avg(96, 100)
      expect(find.text('828 / 840'), findsOneWidget);
      expect(find.text('253 / 258'), findsOneWidget);

      // Source strip has "Source language" and no overflow menu; retire is not a card button.
      expect(find.byKey(const Key('language-source-strip')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('language-source-strip')),
          matching: find.byType(PtMenuButton<String>),
        ),
        findsNothing,
      );
      expect(
        find.text('Source language for content translations.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(PtButton, 'Retire'), findsNothing);
      expect(find.byKey(const ValueKey('retire-en')), findsNothing);
      expect(find.byKey(const ValueKey('language-menu-ar')), findsOneWidget);
      expect(find.byKey(const ValueKey('language-menu-es')), findsOneWidget);

      // Arabic card shows 96%, 2 blockers + "+1 more".
      expect(find.text('96%'), findsOneWidget);
      expect(find.text('12 UI messages missing'), findsOneWidget);
      expect(find.text('5 checklist items untranslated'), findsOneWidget);
      expect(find.text('2 items awaiting approval'), findsNothing);
      expect(find.text('+1 more'), findsOneWidget);

      // Only one filled primary PtButton on the page.
      final primaryButtons = tester
          .widgetList<PtButton>(find.byType(PtButton))
          .where((b) => b.variant == PtButtonVariant.primary)
          .toList();
      expect(primaryButtons.length, 1);
      expect(primaryButtons.first.label, 'Add language');
    },
  );

  testWidgets(
    'review routes with lang and scope=ui only when UI messages are missing',
    (tester) async {
      var visited = '';
      await _pumpWithRouter(
        tester,
        size: const Size(1440, 900),
        overrides: w7aOverrides(),
        onRoute: (loc) => visited = loc,
      );

      await tester.ensureVisible(find.byKey(const ValueKey('review-ar')));
      await tester.tap(find.byKey(const ValueKey('review-ar')));
      await tester.pumpAndSettle();
      expect(visited, '/configuration/translations?lang=ar&scope=ui');

      // Re-pump to test es (missing == 0 -> no scope=ui).
      await _pumpWithRouter(
        tester,
        size: const Size(1440, 900),
        overrides: w7aOverrides(),
        onRoute: (loc) => visited = loc,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('review-es')));
      await tester.tap(find.byKey(const ValueKey('review-es')));
      await tester.pumpAndSettle();
      expect(visited, '/configuration/translations?lang=es');
    },
  );

  testWidgets('retire confirms in PtSheet and calls retireLanguage', (
    tester,
  ) async {
    final api = RecordingLanguagesApi();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7aTestMessages,
      overrides: w7aOverrides(api: api),
      child: const LanguagesPage(),
    );

    await tester.ensureVisible(find.byKey(const ValueKey('language-menu-ar')));
    await tester.tap(find.byKey(const ValueKey('language-menu-ar')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('retire-ar')));
    await tester.pumpAndSettle();

    expect(find.text('Retire language'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('retire-confirm-ar')));
    await tester.pumpAndSettle();

    expect(api.retireCalls, ['ar']);
  });

  testWidgets(
    'at 1024 cards are 2-up and no footer action label is ellipsized at 1024, 768 or 1440',
    (tester) async {
      await pumpShot(
        tester,
        size: const Size(1024, 900),
        messages: w7aTestMessages,
        overrides: w7aOverrides(),
        child: const LanguagesPage(),
      );

      final arCard = tester.getRect(
        find.byKey(const ValueKey('language-card-ar')),
      );
      final esCard = tester.getRect(
        find.byKey(const ValueKey('language-card-es')),
      );
      expect((arCard.top - esCard.top).abs(), lessThan(1.0));
      expect(arCard.left, lessThan(esCard.left));

      for (final size in const <Size>[
        Size(1024, 900),
        Size(768, 1024),
        Size(1440, 900),
      ]) {
        await pumpShot(
          tester,
          size: size,
          messages: w7aTestMessages,
          overrides: w7aOverrides(),
          child: const LanguagesPage(),
        );

        for (final key in const [
          ValueKey('review-ar'),
          ValueKey('language-apps-ar'),
          ValueKey('language-coverage-ar'),
        ]) {
          final textFinder = find.descendant(
            of: find.byKey(key),
            matching: find.byType(Text),
          );
          final textWidget = tester.widget<Text>(textFinder);
          final textBox = tester.renderObject<RenderBox>(textFinder);
          final painter = TextPainter(
            text: TextSpan(text: textWidget.data, style: textWidget.style),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          expect(
            painter.width,
            lessThanOrEqualTo(textBox.size.width + 0.5),
            reason:
                'Action label "${textWidget.data}" was ellipsized at ${size.width}',
          );
        }
      }
    },
  );

  testWidgets(
    'add language sheet searches catalog, creates, and handles 409 error keeping selection',
    (tester) async {
      final api = RecordingLanguagesApi();
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        messages: w7aTestMessages,
        overrides: w7aOverrides(api: api),
        child: const LanguagesPage(),
      );

      await tester.tap(find.byKey(const Key('btn-add-language')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('add-language-option-fr')), findsOneWidget);
      expect(find.byKey(const Key('add-language-option-de')), findsOneWidget);
      // Already-added language 'ar' is hidden.
      expect(find.byKey(const Key('add-language-option-ar')), findsNothing);

      // Search filters to French.
      await tester.enterText(
        find.byKey(const Key('add-language-search')).hitTestable(),
        'fran',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('add-language-option-fr')), findsOneWidget);
      expect(find.byKey(const Key('add-language-option-de')), findsNothing);

      await tester.tap(find.byKey(const Key('add-language-option-fr')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('add-language-summary')), findsNothing);
      expect(find.text('Add Français'), findsOneWidget);

      await tester.tap(find.byKey(const Key('add-language-submit')));
      await tester.pumpAndSettle();
      expect(api.createCalls.length, 1);
      expect(api.createCalls.first.code, 'fr');

      // Now verify 409 keeps selection and shows mapped error.
      final conflictApi = RecordingLanguagesApi(
        createError: const AppFailure(
          code: 'LANGUAGE_EXISTS',
          messageKey: 'languages.add.error.exists',
          statusCode: 409,
        ),
      );
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        messages: w7aTestMessages,
        overrides: w7aOverrides(api: conflictApi),
        child: const LanguagesPage(),
      );
      await tester.tap(find.byKey(const Key('btn-add-language')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-language-option-fr')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-language-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('add-language-error')), findsOneWidget);
      expect(
        find.text(
          'This language is already live. Open it from the list to manage its translations.',
        ),
        findsOneWidget,
      );
      expect(find.text('Add Français'), findsOneWidget);
    },
  );

  testWidgets('add language catalog failure shows PtError and retry reloads', (
    tester,
  ) async {
    final api = RecordingLanguagesApi()..catalogFailuresRemaining = 1;
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7aTestMessages,
      overrides: w7aOverrides(api: api),
      child: const LanguagesPage(),
    );

    await tester.tap(find.byKey(const Key('btn-add-language')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('add-language-catalog-error')), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(api.catalogCalls, 2);
    expect(find.byKey(const Key('add-language-option-fr')), findsOneWidget);
  });

  testWidgets(
    'app coverage sheet displays namespace rows and empty/error states work',
    (tester) async {
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        messages: w7aTestMessages,
        overrides: w7aOverrides(),
        child: const LanguagesPage(),
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('language-apps-ar')),
      );
      await tester.tap(find.byKey(const ValueKey('language-apps-ar')));
      await tester.pumpAndSettle();

      expect(find.text('Admin console'), findsOneWidget);
      expect(find.text('180 of 185'), findsOneWidget);
      expect(
        find.text('No catalog yet — this app falls back to English'),
        findsOneWidget,
      );

      // Coverage details ghost button opens per-namespace sheet.
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        messages: w7aTestMessages,
        overrides: w7aOverrides(),
        child: const LanguagesPage(),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('language-coverage-ar')),
      );
      await tester.tap(find.byKey(const ValueKey('language-coverage-ar')));
      await tester.pumpAndSettle();
      expect(find.text('items'), findsOneWidget);
      expect(find.text('115 / 120'), findsOneWidget);

      // Empty (source language only).
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        messages: w7aTestMessages,
        overrides: w7aOverrides(languages: [w7aLanguagesFixture.first]),
        child: const LanguagesPage(),
      );
      expect(find.text('No target languages yet'), findsOneWidget);

      // Error + retry.
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        messages: w7aTestMessages,
        overrides: platformBaseOverrides(
          messages: w7aTestMessages,
          extra: [
            platformLanguagesProvider.overrideWith(
              (ref) => Future<List<PlatformLanguage>>.error('boom'),
            ),
            translationCoverageProvider.overrideWith(
              (ref) async => fixtureTranslationCoverage,
            ),
          ],
        ),
        child: const LanguagesPage(),
      );
      expect(find.byType(PtError), findsOneWidget);
    },
  );

  testWidgets(
    'phone 390 uses floating primary, RTL and 200% scale render cleanly',
    (tester) async {
      await pumpShot(
        tester,
        size: const Size(390, 844),
        messages: w7aTestMessages,
        overrides: w7aOverrides(),
        child: const LanguagesPage(),
      );
      expect(find.byType(PtFloatingAction), findsOneWidget);
      expect(tester.takeException(), isNull);

      await pumpShot(
        tester,
        size: const Size(390, 844),
        textScale: 2.0,
        messages: w7aTestMessages,
        overrides: w7aOverrides(),
        child: const LanguagesPage(),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('language-source-strip')), findsOneWidget);
      expect(find.text('98%'), findsOneWidget);
      expect(find.text('828 / 840'), findsOneWidget);
      expect(find.text('253 / 258'), findsOneWidget);

      await pumpShot(
        tester,
        size: const Size(390, 844),
        locale: const Locale('ar'),
        textScale: 2.0,
        messages: w7aTestMessages,
        overrides: w7aOverrides(),
        child: const LanguagesPage(),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'source state-chip row scrolls horizontally with a trailing inset',
    (tester) async {
      await pumpShot(
        tester,
        size: const Size(390, 844),
        textScale: 2.0,
        messages: w7aTestMessages,
        overrides: w7aOverrides(),
        child: const LanguagesPage(),
      );
      expect(tester.takeException(), isNull);

      final strip = find.byKey(const Key('language-source-strip'));
      expect(strip, findsOneWidget);
      final scrollers = find.descendant(
        of: strip,
        matching: find.byType(SingleChildScrollView),
      );
      expect(scrollers, findsOneWidget);
      expect(
        tester.widget<SingleChildScrollView>(scrollers).scrollDirection,
        Axis.horizontal,
      );
      // The last item inside the horizontal scroll view is the 12px
      // trailing inset after the final (status) chip.
      final row = tester.widget<Row>(
        find.descendant(of: scrollers, matching: find.byType(Row)).first,
      );
      final trailing = row.children.last;
      expect(trailing, isA<SizedBox>());
      expect((trailing as SizedBox).width, 12);
    },
  );

  testWidgets('coverage summary counters are live regions and announce once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final readinessState = _mutableState<Map<String, LanguageReadiness>>(
      w7aReadinessFixture,
    );
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7aTestMessages,
      overrides: w7aOverrides(
        readinessOverride: readinessProvider.overrideWith(
          (ref, code) async =>
              ref.watch(readinessState)[code] ??
              LanguageReadiness.fromJson(<String, dynamic>{'language': code}),
        ),
      ),
      child: const LanguagesPage(),
    );
    final probe = LiveRegionProbe(tester)..start();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LanguagesPage)),
    );

    final overall = tester.getSemantics(
      find.bySemanticsLabel(RegExp('^Overall readiness: ')),
    );
    expect(
      overall.getSemanticsData().flagsCollection.isLiveRegion,
      isTrue,
      reason: 'overall readiness must be a live region',
    );
    expect(overall.label, 'Overall readiness: 98%');

    container.read(readinessState.notifier).set(<String, LanguageReadiness>{
      ...w7aReadinessFixture,
      'ar': LanguageReadiness.fromJson(const <String, dynamic>{
        'language': 'ar',
        'status': 'LIVE',
        'nativeName': 'العربية',
        'direction': 'RTL',
        'isDefault': false,
        'readinessPercent': 100,
        'uiMessages': <String, dynamic>{
          'total': 420,
          'approved': 408,
          'missing': 12,
          'changed': 0,
        },
        'content': <String, dynamic>{
          'items': <String, dynamic>{'total': 120, 'approved': 115},
          'categories': <String, dynamic>{'total': 18, 'approved': 18},
        },
        'blockers': <Map<String, dynamic>>[
          {
            'code': 'UI_MISSING',
            'tab': 'ui',
            'count': 12,
            'message': '12 UI messages missing',
          },
          {
            'code': 'ITEM_MISSING',
            'tab': 'items',
            'count': 5,
            'message': '5 checklist items untranslated',
          },
          {
            'code': 'REVIEW_PENDING',
            'tab': 'review',
            'count': 2,
            'message': '2 items awaiting approval',
          },
        ],
      }),
    });
    await tester.pumpAndSettle();

    final announced = probe.take();
    expect(
      announced.where((label) => label.startsWith('Overall readiness:')),
      <String>['Overall readiness: 100%'],
    );
    handle.dispose();
  });
}

class _Mutable<T> extends Notifier<T> {
  _Mutable(this._initial);

  final T _initial;

  @override
  T build() => _initial;

  void set(T value) => state = value;
}

NotifierProvider<_Mutable<T>, T> _mutableState<T>(T initial) =>
    NotifierProvider<_Mutable<T>, T>(() => _Mutable<T>(initial));
