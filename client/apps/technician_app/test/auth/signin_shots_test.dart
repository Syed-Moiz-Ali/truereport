/// Real-font golden screenshots of the Pit Lane sign-in across states and sizes.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/pit.dart';

import 'support/auth_sample.dart';

Future<void> _shot(
  WidgetTester tester, {
  required String name,
  required PreviewAuthState state,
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
    UiStringsScope(
      strings: UiStrings.fromMessages(data.messages),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildPitTheme(AppTheme.light),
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
        home: AuthPreviewScreen(data: data, state: state),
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
    await _shot(
      tester,
      name: 'signin_390',
      state: PreviewAuthState.normal,
      width: 390,
      height: 844,
    );
  });

  testWidgets('signin_390_error', (tester) async {
    await _shot(
      tester,
      name: 'signin_390_error',
      state: PreviewAuthState.error,
      width: 390,
      height: 844,
    );
  });

  testWidgets('signin_390_submitting', (tester) async {
    await _shot(
      tester,
      name: 'signin_390_submitting',
      state: PreviewAuthState.submitting,
      width: 390,
      height: 844,
    );
  });

  testWidgets('signin_390_rtl', (tester) async {
    await _shot(
      tester,
      name: 'signin_390_rtl',
      state: PreviewAuthState.normal,
      width: 390,
      height: 844,
      rtl: true,
    );
  });

  testWidgets('signin_390_200', (tester) async {
    await _shot(
      tester,
      name: 'signin_390_200',
      state: PreviewAuthState.normal,
      width: 390,
      height: 844,
      scale: 2.0,
    );
  });

  testWidgets('signin_390_offline', (tester) async {
    await _shot(
      tester,
      name: 'signin_390_offline',
      state: PreviewAuthState.offline,
      width: 390,
      height: 844,
    );
  });

  testWidgets('signin_1440', (tester) async {
    await _shot(
      tester,
      name: 'signin_1440',
      state: PreviewAuthState.normal,
      width: 1440,
      height: 900,
    );
  });

  testWidgets('signin_1440_rtl', (tester) async {
    await _shot(
      tester,
      name: 'signin_1440_rtl',
      state: PreviewAuthState.normal,
      width: 1440,
      height: 900,
      rtl: true,
    );
  });
}
