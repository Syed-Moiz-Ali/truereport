import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/languages/languages_page.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'languages_test.dart';

void main() {
  testWidgets('languages_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: w7aTestMessages,
      overrides: w7aOverrides(),
      child: const LanguagesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_390.png');
  });

  testWidgets('languages_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      messages: w7aTestMessages,
      overrides: w7aOverrides(),
      child: const LanguagesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_390_rtl.png');
  });

  testWidgets('languages_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      messages: w7aTestMessages,
      overrides: w7aOverrides(),
      child: const LanguagesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_390_200.png');
  });

  testWidgets('languages_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      messages: w7aTestMessages,
      overrides: w7aOverrides(),
      child: const LanguagesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_768.png');
  });

  testWidgets('languages_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      messages: w7aTestMessages,
      overrides: w7aOverrides(),
      child: const LanguagesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_1024.png');
  });

  testWidgets('languages_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7aTestMessages,
      overrides: w7aOverrides(),
      child: const LanguagesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_1440.png');
  });

  testWidgets('languages_loading', (tester) async {
    final completer = Completer<List<PlatformLanguage>>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7aTestMessages,
      overrides: platformBaseOverrides(
        messages: w7aTestMessages,
        extra: <Override>[
          platformLanguagesProvider.overrideWith((ref) => completer.future),
          translationCoverageProvider.overrideWith(
            (ref) async => fixtureTranslationCoverage,
          ),
        ],
      ),
      child: const LanguagesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_loading.png');
  });

  testWidgets('languages_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7aTestMessages,
      overrides: w7aOverrides(
        languages: <PlatformLanguage>[w7aLanguagesFixture.first],
      ),
      child: const LanguagesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_empty.png');
  });

  testWidgets('languages_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7aTestMessages,
      overrides: platformBaseOverrides(
        messages: w7aTestMessages,
        extra: <Override>[
          platformLanguagesProvider.overrideWith(
            (ref) => Future<List<PlatformLanguage>>.error('failed'),
          ),
          translationCoverageProvider.overrideWith(
            (ref) async => fixtureTranslationCoverage,
          ),
        ],
      ),
      child: const LanguagesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_error.png');
  });

  testWidgets('languages_add_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7aTestMessages,
      overrides: w7aOverrides(),
      child: const LanguagesPage(),
    );
    await tester.tap(find.byKey(const Key('btn-add-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-language-option-fr')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_add_sheet.png');
  });

  testWidgets('languages_coverage_sheet', (tester) async {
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
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_coverage_sheet.png');
  });

  testWidgets('languages_card_menu', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7aTestMessages,
      overrides: w7aOverrides(),
      child: const LanguagesPage(),
    );
    await tester.tap(find.byKey(const ValueKey('language-menu-ar')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/languages_card_menu.png');
  });
}
