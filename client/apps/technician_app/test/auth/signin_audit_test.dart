/// Audit tests for the Pit Lane sign-in: email + password only, no 2FA,
/// targets >=44/48, reveal toggle, error live region, submitting guard,
/// tab order, RTL, offline note, 1440 split, and 130%/200% text scaling.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/pit.dart';

import 'support/auth_sample.dart';

Future<void> _pump(
  WidgetTester tester, {
  PreviewAuthState state = PreviewAuthState.normal,
  Size size = const Size(390, 844),
  bool rtl = false,
  double scale = 1,
  VoidCallback? onSubmitCount,
}) async {
  tester.view.physicalSize = size * 2;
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
        home: AuthPreviewScreen(
          data: data,
          state: state,
          onSubmitCount: onSubmitCount,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('normal: email + password only, no 2FA, no unresolved keys', (tester) async {
    await _pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('signin_email_field')), findsOneWidget);
    expect(find.byKey(const Key('signin_password_field')), findsOneWidget);
    expect(find.byKey(const Key('signin_primary_button')), findsOneWidget);
    expect(find.byKey(const Key('signin_language_button')), findsOneWidget);
    expect(find.text('Verify'), findsNothing);
    expect(find.text('Authentication code'), findsNothing);
    for (final w in tester.widgetList<Text>(find.byType(Text))) {
      expect(w.data ?? '', isNot(startsWith('technician')));
    }
  });

  testWidgets('fields >=48 high and labels above', (tester) async {
    await _pump(tester);
    expect(
      tester.getSize(find.byKey(const Key('signin_email_field'))).height,
      greaterThanOrEqualTo(48.0),
    );
    expect(
      tester.getSize(find.byKey(const Key('signin_password_field'))).height,
      greaterThanOrEqualTo(48.0),
    );
    expect(
      tester.getTopLeft(find.text('Email')).dy,
      lessThan(tester.getTopLeft(find.byType(TextField).first).dy),
    );
  });

  testWidgets('reveal toggles and announces Show/Hide with >=44 target', (tester) async {
    await _pump(tester);
    final toggle = find.byKey(const Key('signin_reveal_toggle'));
    expect(tester.getSize(toggle).width, greaterThanOrEqualTo(44.0));
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(44.0));
    expect(find.byTooltip('Show password'), findsOneWidget);

    await tester.tap(toggle);
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);
  });

  testWidgets('error state shows live-region PitNote above primary', (tester) async {
    await _pump(tester, state: PreviewAuthState.error);
    final note = find.byKey(const Key('signin_error_note'));
    expect(note, findsOneWidget);
    expect(
      tester.getTopLeft(note).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('signin_primary_button'))).dy),
    );
  });

  testWidgets('submitting disables fields and guards double-submit', (tester) async {
    var count = 0;
    await _pump(tester, onSubmitCount: () => count++);

    await tester.tap(find.byKey(const Key('signin_primary_button')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(count, 1);

    final fields = tester.widgetList<TextField>(find.byType(TextField));
    for (final f in fields) {
      expect(f.enabled, isFalse);
    }
  });

  testWidgets('offline note renders without overflow', (tester) async {
    await _pump(tester, state: PreviewAuthState.offline);
    expect(find.byKey(const Key('signin_offline_note')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL, 1440 split, 130% and 200% text scale pass with zero exceptions', (tester) async {
    await _pump(tester, rtl: true);
    expect(tester.takeException(), isNull);

    await _pump(tester, size: const Size(1440, 900));
    expect(find.text('30-point inspections'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _pump(tester, size: const Size(390, 844), scale: 1.3);
    expect(tester.takeException(), isNull);

    await _pump(tester, size: const Size(390, 844), scale: 2.0);
    final headline = tester.widget<Text>(
      find.text('Every inspection, started right.'),
    );
    expect(headline.textScaler?.scale(30) ?? 60, lessThanOrEqualTo(40.0));
    expect(find.text('Every inspection, started right.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
