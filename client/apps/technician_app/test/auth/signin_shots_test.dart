/// Real-font golden screenshots of the Torque sign-in (T1): 390, RTL,
/// 200% text, and 768 stacked. The split layout (>=900) is covered by the
/// behaviour tests, not a golden.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/auth/signin/technician_sign_in_page.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/auth_sample.dart';

Future<void> _shot(
  WidgetTester tester, {
  required String name,
  required double width,
  required double height,
  bool rtl = false,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final data = PreviewAuthData(arabic: rtl);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(() => FakeSignInController()),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(data.messages),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
          locale: Locale(rtl ? 'ar' : 'en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, child) => Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          home: const TechnicianSignInPage(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));

  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('screenshots/$name.png'),
  );
}

/// L2-03 bundled-ARB variant: real generated strings for [code] through
/// the production `uiStringsProvider` + bundled locale seed (the hand-map
/// [_shot] above stays the EN/RTL baseline and its goldens are untouched).
Future<void> _bundledShot(
  WidgetTester tester, {
  required String name,
  required String code,
}) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(() => FakeSignInController()),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
        bundledLocaleProvider(technicianUiMessageClient).overrideWith(
          () => BundledLocaleController(
            technicianUiMessageClient,
            initialCode: code,
          ),
        ),
      ],
      child: Consumer(
        builder: (context, ref, _) => UiStringsScope(
          strings: ref.watch(uiStringsProvider),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTorqueTheme(AppTheme.light),
            locale: Locale(code),
            supportedLocales: bundledSupportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              CommonLocalizations.delegate,
              TechnicianLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            builder: (context, child) => Directionality(
              textDirection: bundledIsRtlLocale(Locale(code))
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const TechnicianSignInPage(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));

  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('screenshots/$name.png'),
  );
}

void main() {
  testWidgets('signin_390', (tester) async {
    await _shot(tester, name: 'signin_390', width: 390, height: 844);
  });

  testWidgets('signin_390_rtl', (tester) async {
    await _shot(
      tester,
      name: 'signin_390_rtl',
      width: 390,
      height: 844,
      rtl: true,
    );
  });

  testWidgets('signin_390_200', (tester) async {
    await _shot(
      tester,
      name: 'signin_390_200',
      width: 390,
      height: 844,
      scale: 2.0,
    );
  });

  testWidgets('signin_768', (tester) async {
    await _shot(tester, name: 'signin_768', width: 768, height: 1024);
  });

  testWidgets('signin_390_es', (tester) async {
    await _bundledShot(tester, name: 'signin_390_es', code: 'es');
  });

  testWidgets('signin_390_ar', (tester) async {
    await _bundledShot(tester, name: 'signin_390_ar', code: 'ar');
  });
}
