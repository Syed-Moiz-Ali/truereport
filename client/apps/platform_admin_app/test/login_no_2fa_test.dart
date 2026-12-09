/// F-2fa-ui (D5): the platform sign-in never shows a 2FA code field unless
/// the server issues a challenge — and the server never does (2FA disabled
/// by product decision; enroll 403 / TOTP_DISABLED 409).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/auth/platform_login_page.dart';

import 'support/overrides.dart';
import 'support/shot.dart';

void main() {
  testWidgets('fresh sign-in shows email+password, no 2FA code field', (
    tester,
  ) async {
    await pumpShot(
      tester,
      overrides: platformBaseOverrides(session: null),
      child: const PlatformLoginPage(),
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
    expect(find.byKey(const Key('sign-in-password')), findsOneWidget);
    expect(find.byKey(const Key('sign-in-code')), findsNothing);
  });
}
