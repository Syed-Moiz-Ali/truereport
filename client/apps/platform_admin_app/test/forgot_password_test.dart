/// M0-08: platform sign-in forgot-password flow — entry visible, email
/// validation, neutral confirmation, cancel, and the 429 message.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/auth/platform_login_page.dart';

import 'support/overrides.dart';
import 'support/shot.dart';

void main() {
  testWidgets('forgot flow: validation, neutral sent state, cancel', (
    tester,
  ) async {
    final controller = TestPlatformAuthController(null);
    await pumpShot(
      tester,
      overrides: platformBaseOverrides(
        session: null,
        authController: controller,
      ),
      child: const PlatformLoginPage(),
    );

    expect(find.byKey(const Key('sign-in-forgot-password')), findsOneWidget);
    await tester.tap(find.byKey(const Key('sign-in-forgot-password')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot-password-email')), findsOneWidget);

    // Invalid email is rejected locally; nothing is sent.
    await tester.enterText(
      find.byKey(const Key('forgot-password-email')),
      'not-an-email',
    );
    await tester.tap(find.byKey(const Key('forgot-password-send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot-password-error')), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(controller.forgotCalls, isEmpty);

    // Cancel returns to sign-in without sending.
    await tester.tap(find.byKey(const Key('forgot-password-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot-password-email')), findsNothing);
    expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
    expect(controller.forgotCalls, isEmpty);

    // Valid email: neutral confirmation, recorded call.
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
    final controller = TestPlatformAuthController(null)
      ..forgotFailureCode = 'RATE_LIMITED';
    await pumpShot(
      tester,
      overrides: platformBaseOverrides(
        session: null,
        authController: controller,
      ),
      child: const PlatformLoginPage(),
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
