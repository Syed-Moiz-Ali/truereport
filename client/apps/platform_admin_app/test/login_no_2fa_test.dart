/// F-2fa-ui (D5): the platform sign-in never shows a 2FA code field unless
/// the server issues a challenge — and the server never does (2FA disabled
/// by product decision; enroll 403 / TOTP_DISABLED 409).
library;

import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/src/features/auth/platform_login_page.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

class _SignedOut extends AuthController {
  @override
  Future<Session?> build() async => null;
}

UiMessageStrings _emptyStrings() => const UiMessageStrings(
  catalogs: <String, Map<String, Map<String, String>>>{},
  activeLanguage: 'en',
  defaultLanguage: 'en',
);

void main() {
  testWidgets('fresh sign-in shows email+password, no 2FA code field', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_SignedOut.new),
          uiStringsProvider.overrideWithValue(_emptyStrings()),
        ],
        child: const MaterialApp(home: PlatformLoginPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
    expect(find.byKey(const Key('sign-in-password')), findsOneWidget);
    expect(find.byKey(const Key('sign-in-code')), findsNothing);
  });
}
