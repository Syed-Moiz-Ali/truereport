/// Batch 3 QB-6: unknown technician route renders an explicit 404 with a
/// way home instead of a blank loader.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/technician_router.dart';

class _SignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
    user: User(
      id: 'tech-17',
      email: 'omar.haddad@truereport.test',
      displayName: 'Omar Haddad',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[],
  );
}

void main() {
  testWidgets('unknown route shows 404 with a way home', (tester) async {
    final container = ProviderContainer(
      overrides: [authControllerProvider.overrideWith(_SignedIn.new)],
    );
    addTearDown(container.dispose);
    final router = container.read(technicianRouterProvider);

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
