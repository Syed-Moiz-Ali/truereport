import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

/// Pumps [child] inside a real-font [MaterialApp] with [wsTheme()],
/// [UiStringsScope], [ProviderScope], fixed DPR (1.0), [size], [locale], and
/// [textScale].
Future<void> pumpShot(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(1280, 900),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  List<Override> overrides = const <Override>[],
  Map<String, String> messages = const <String, String>{},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: overrides,
      child: UiStringsScope(
        strings: UiStrings.fromMessages(messages),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: wsTheme(),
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
          home: child,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Asserts that the root widget matches [golden] via [matchesGoldenFile].
Future<void> expectShot(WidgetTester tester, String golden) async {
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}
