/// M1-01 / P-G1 router-level proof: a WORKSHOP_ADMIN session in the
/// platform app lands on /unauthorized (never the dashboard), and
/// signing out from there returns to /signin.
library;

import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/platform_router.dart';

import 'support/overrides.dart';

const Session _workshopSession = Session(
  accessToken: 'test-token',
  refreshToken: 'test-refresh',
  user: User(
    id: 'ws-admin-1',
    email: 'admin@workshop.test',
    displayName: 'Workshop Admin',
    platformAdmin: false,
    totpEnabled: false,
  ),
  memberships: <Membership>[
    Membership(
      workshopId: 'ws-1',
      workshopName: 'Workshop',
      role: Role.workshopAdmin,
    ),
  ],
);

void main() {
  testWidgets(
    'workshop session lands on unauthorized, sign-out returns to sign-in',
    (tester) async {
      final controller = TestPlatformAuthController(_workshopSession);
      await tester.pumpWidget(
        ProviderScope(
          overrides: platformBaseOverrides(
            session: null,
            authController: controller,
          ),
          child: Consumer(
            builder: (context, ref, _) => MaterialApp.router(
              theme: platformTheme(),
              routerConfig: ref.watch(platformRouterProvider),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('platform-unauthorized')), findsOneWidget);
      expect(find.text('Not a platform administrator'), findsOneWidget);
      expect(find.byKey(const Key('sign-in-email')), findsNothing);

      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('platform-unauthorized')), findsNothing);
      expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
    },
  );
}
