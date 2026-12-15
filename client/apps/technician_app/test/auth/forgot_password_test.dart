/// M0-08: technician sign-in forgot-password flow — entry visible,
/// email validation, neutral confirmation, cancel, and the 429 message.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/auth/signin/technician_sign_in_page.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/auth_sample.dart';

Future<FakeSignInController> _pump(
  WidgetTester tester,
  FakeSignInController controller,
) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  const data = PreviewAuthData(arabic: false);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(() => controller),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(data.messages),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
          locale: const Locale('en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, child) => Directionality(
            textDirection: TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const TechnicianSignInPage(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('forgot flow: validation, neutral sent state, cancel', (
    tester,
  ) async {
    final controller = await _pump(tester, FakeSignInController());

    expect(find.byKey(const Key('sign-in-forgot-password')), findsOneWidget);
    await tester.tap(find.byKey(const Key('sign-in-forgot-password')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot-password-email')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('forgot-password-email')),
      'not-an-email',
    );
    await tester.tap(find.byKey(const Key('forgot-password-send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot-password-error')), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(controller.forgotCalls, isEmpty);

    await tester.tap(find.byKey(const Key('forgot-password-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot-password-email')), findsNothing);
    expect(controller.forgotCalls, isEmpty);

    await tester.tap(find.byKey(const Key('sign-in-forgot-password')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('forgot-password-email')),
      'someone@workshop.ae',
    );
    await tester.tap(find.byKey(const Key('forgot-password-send')));
    await tester.pumpAndSettle();
    expect(controller.forgotCalls, ['someone@workshop.ae']);
    expect(find.byKey(const Key('forgot-password-sent')), findsOneWidget);
    expect(
      find.text(
        "If an account exists for that email, we've sent a reset link.",
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('forgot-password-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot-password-sent')), findsNothing);
  });

  testWidgets('forgot flow: 429 shows the localized too-many-attempts copy', (
    tester,
  ) async {
    await _pump(
      tester,
      FakeSignInController(forgotFailureCode: 'RATE_LIMITED'),
    );

    await tester.tap(find.byKey(const Key('sign-in-forgot-password')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('forgot-password-email')),
      'someone@workshop.ae',
    );
    await tester.tap(find.byKey(const Key('forgot-password-send')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('forgot-password-error')), findsOneWidget);
    expect(find.text('Too many attempts. Try again shortly.'), findsOneWidget);
    expect(find.byKey(const Key('forgot-password-sent')), findsNothing);
  });
}
