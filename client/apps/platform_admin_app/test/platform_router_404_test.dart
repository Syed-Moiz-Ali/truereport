import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/src/platform_router.dart';

class _SignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
    user: User(
      id: 'platform-1',
      email: 'platform@truereport.test',
      displayName: 'Platform Admin',
      platformAdmin: true,
      totpEnabled: false,
    ),
    memberships: <Membership>[],
  );
}

void main() {
  setUp(() {
    // The 404 copy comes from the backend bundle; without it the button label
    // resolves to an empty string.
    setRemoteEnglish(const <String, String>{
      'button.back': 'Back to dashboard',
    });
  });
  tearDown(clearRemoteEnglish);

  testWidgets('unknown route shows 404 with a way home', (tester) async {
    final container = ProviderContainer(
      overrides: [authControllerProvider.overrideWith(_SignedIn.new)],
    );
    addTearDown(container.dispose);
    final router = container.read(platformRouterProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.go('/no-such-route-xyz');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('404'), findsOneWidget);
    expect(find.text('Back to dashboard'), findsOneWidget);
  });
}
