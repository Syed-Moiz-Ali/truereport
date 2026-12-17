import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

/// Pumps [child] inside a real-font [MaterialApp] with [wsTheme()],
/// [UiStringsScope], [ProviderScope], fixed DPR (1.0), [size], [locale], and
/// [textScale].
///
/// Bundled mode (L2-02): serve the real bridge [UiStrings] from
/// `uiStringsProvider` (callers seed the bundled locale via
/// `workshopOverrides(activeLanguage: ...)`) instead of the hand-written
/// [messages] map, with the bundled supported locales + delegates.
Future<void> pumpShot(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(1280, 900),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  List<Override> overrides = const <Override>[],
  Map<String, String> messages = const <String, String>{},
  bool bundled = false,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final materialApp = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme ?? wsTheme(),
    locale: locale,
    supportedLocales: bundled
        ? bundledSupportedLocales
        : const <Locale>[Locale('en'), Locale('ar')],
    localizationsDelegates: bundled
        ? const <LocalizationsDelegate<dynamic>>[
            CommonLocalizations.delegate,
            WorkshopAdminLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ]
        : const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner ?? const SizedBox.shrink(),
    ),
    home: child,
  );

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: overrides,
      child: bundled
          ? Consumer(
              builder: (context, ref, _) => UiStringsScope(
                strings: ref.watch(uiStringsProvider),
                child: materialApp,
              ),
            )
          : UiStringsScope(
              strings: UiStrings.fromMessages(messages),
              child: materialApp,
            ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Asserts that the root widget matches [golden] via [matchesGoldenFile].
Future<void> expectShot(WidgetTester tester, String golden) async {
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}
