/// M0-08: workshop sign-in forgot-password flow — entry visible, email
/// validation, neutral confirmation, cancel, and the 429 message.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/auth/workshop_login_page.dart';

import 'support/overrides.dart';

const Map<String, String> _messages = <String, String>{
  'forgotPassword': 'Forgot password?',
  'auth.forgotPasswordTitle': 'Reset your password',
  'auth.forgotPasswordBody':
      "Enter your sign-in email and we'll send you a reset link.",
  'auth.forgotPasswordSend': 'Send reset link',
  'auth.forgotPasswordSent':
      "If an account exists for that email, we've sent a reset link.",
  'auth.tooManyAttempts': 'Too many attempts. Try again shortly.',
  'button.cancel': 'Cancel',
  'button.close': 'Close',
  'requiredField': 'This field is required.',
  'invalidEmail': 'Enter a valid email address.',
  'genericError': 'Something went wrong. Try again.',
  'emailLabel': 'Email',
};

Future<TestAuthController> _pump(WidgetTester tester) async {
  final controller = TestAuthController(fixtureSession);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authControllerProvider.overrideWith(() => controller)],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_messages),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const WorkshopLoginPage(),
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
    final controller = await _pump(tester);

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
    final controller = await _pump(tester)
      ..forgotFailureCode = 'RATE_LIMITED';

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
    expect(controller.forgotCalls, ['someone@workshop.ae']);
  });
}
