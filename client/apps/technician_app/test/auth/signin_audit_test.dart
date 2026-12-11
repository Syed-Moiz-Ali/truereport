/// Behaviour tests for the Torque sign-in (T1): the production
/// TechnicianSignInPage driven by a fake AuthController — email + password
/// only, no 2FA, >=56 fields / >=48 targets, reveal toggle, error banner
/// above the primary, submitting guard, offline note, mapped API errors,
/// RTL, split layout, and 200% text scaling.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/auth/signin/technician_sign_in_page.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/auth_sample.dart';

Future<FakeSignInController> _pump(
  WidgetTester tester, {
  PreviewAuthState state = PreviewAuthState.normal,
  Size size = const Size(390, 844),
  bool rtl = false,
  double scale = 1,
  FakeSignInController? controller,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final auth = controller ?? previewAuthController(state);
  final data = PreviewAuthData(arabic: rtl);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(() => auth),
        connectivityProvider.overrideWith(
          (ref) => Stream.value(state != PreviewAuthState.offline),
        ),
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
  await tester.pump(const Duration(milliseconds: 100));
  return auth;
}

Future<void> _enterCredentials(WidgetTester tester) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('signin_email_field')),
      matching: find.byType(TextField),
    ),
    'ahmed@workshop.ae',
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('signin_password_field')),
      matching: find.byType(TextField),
    ),
    'correct horse',
  );
}

void main() {
  testWidgets('normal: email + password only, no 2FA, no unresolved keys', (
    tester,
  ) async {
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

  testWidgets('fields >=56 high and labels above', (tester) async {
    await _pump(tester);
    expect(
      tester.getSize(find.byKey(const Key('signin_email_field'))).height,
      greaterThanOrEqualTo(56.0),
    );
    expect(
      tester.getSize(find.byKey(const Key('signin_password_field'))).height,
      greaterThanOrEqualTo(56.0),
    );
    expect(
      tester.getTopLeft(find.text('Email')).dy,
      lessThan(tester.getTopLeft(find.byType(TextField).first).dy),
    );
  });

  testWidgets('reveal toggles and announces Show/Hide with >=48 target', (
    tester,
  ) async {
    await _pump(tester);
    final toggle = find.byKey(const Key('signin_reveal_toggle'));
    expect(tester.getSize(toggle).width, greaterThanOrEqualTo(48.0));
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48.0));
    expect(find.byTooltip('Show password'), findsOneWidget);

    await tester.tap(toggle);
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);
  });

  testWidgets('empty submit shows inline errors and focuses email', (
    tester,
  ) async {
    final auth = await _pump(tester);
    await tester.tap(find.byKey(const Key('signin_primary_button')));
    await tester.pumpAndSettle();

    expect(auth.signInCalls, 0);
    expect(find.text('This field is required.'), findsWidgets);
    final emailField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('signin_email_field')),
        matching: find.byType(TextField),
      ),
    );
    expect(emailField.focusNode?.hasFocus, isTrue);
  });

  testWidgets('invalid email shows inline error and never calls auth', (
    tester,
  ) async {
    final auth = await _pump(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('signin_email_field')),
        matching: find.byType(TextField),
      ),
      'not-an-email',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('signin_password_field')),
        matching: find.byType(TextField),
      ),
      'secret',
    );
    await tester.tap(find.byKey(const Key('signin_primary_button')));
    await tester.pumpAndSettle();

    expect(auth.signInCalls, 0);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('API invalid credentials maps to the error banner', (
    tester,
  ) async {
    await _pump(tester, state: PreviewAuthState.error);
    await _enterCredentials(tester);
    await tester.tap(find.byKey(const Key('signin_primary_button')));
    await tester.pumpAndSettle();

    final note = find.byKey(const Key('signin_error_note'));
    expect(note, findsOneWidget);
    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(
      tester.getTopLeft(note).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('signin_primary_button'))).dy,
      ),
    );
  });

  testWidgets('network failure maps to the network banner copy', (
    tester,
  ) async {
    final auth = FakeSignInController(failureCode: 'NETWORK');
    await _pump(tester, controller: auth);
    await _enterCredentials(tester);
    await tester.tap(find.byKey(const Key('signin_primary_button')));
    await tester.pumpAndSettle();

    expect(auth.signInCalls, 1);
    expect(
      find.text('Cannot reach the server. Check your connection.'),
      findsOneWidget,
    );
  });

  testWidgets('submitting disables fields and guards double-submit', (
    tester,
  ) async {
    final auth = await _pump(tester, state: PreviewAuthState.submitting);
    await _enterCredentials(tester);

    await tester.tap(find.byKey(const Key('signin_primary_button')));
    await tester.pump();
    expect(auth.signInCalls, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(auth.signInCalls, 1);

    final fields = tester.widgetList<TextField>(find.byType(TextField));
    for (final f in fields) {
      expect(f.enabled, isFalse);
    }
  });

  testWidgets('success calls auth once with entered credentials', (
    tester,
  ) async {
    final auth = await _pump(tester);
    await _enterCredentials(tester);
    await tester.tap(find.byKey(const Key('signin_primary_button')));
    await tester.pumpAndSettle();

    expect(auth.signInCalls, 1);
    expect(auth.lastEmail, 'ahmed@workshop.ae');
    expect(find.byKey(const Key('signin_error_note')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('offline note renders without overflow', (tester) async {
    await _pump(tester, state: PreviewAuthState.offline);
    expect(find.byKey(const Key('signin_offline_note')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'RTL, 1440 split, 130% and 200% text scale pass with zero exceptions',
    (tester) async {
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
    },
  );
}
