import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_router.dart';

class _SignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
    user: User(
      id: 'ws-admin-1',
      email: 'workshop@truereport.test',
      displayName: 'Workshop Admin',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      Membership(
        workshopId: 'ws-1',
        workshopName: 'QA Workshop',
        role: Role.workshopAdmin,
      ),
    ],
  );
}

void main() {
  testWidgets('unknown route shows 404 with a way home', (tester) async {
    final container = ProviderContainer(
      overrides: [authControllerProvider.overrideWith(_SignedIn.new)],
    );
    addTearDown(container.dispose);
    final router = container.read(adminRouterProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    router.go('/no-such-route-xyz');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('404'), findsOneWidget);
    expect(find.byType(AppButton), findsOneWidget);
  });
}
