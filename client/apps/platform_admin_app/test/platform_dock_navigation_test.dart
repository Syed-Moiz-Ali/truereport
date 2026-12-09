import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/components/shell/platform_dock.dart';

import 'support/overrides.dart';

void main() {
  testWidgets(
    'dock navigates even when the host screen passes no onNavigate callback',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/dashboard',
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => const Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: PlatformDock(currentRoute: '/dashboard'),
              ),
            ),
          ),
          GoRoute(
            path: '/workshops',
            builder: (context, state) =>
                const Scaffold(body: Text('workshops-page')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: platformBaseOverrides(),
          child: UiStringsScope(
            strings: UiStrings.fromRemoteEnglish(),
            child: MaterialApp.router(
              theme: platformTheme(),
              routerConfig: router,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav-workshops')));
      await tester.pumpAndSettle();

      expect(find.text('workshops-page'), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, '/workshops');
      expect(tester.takeException(), isNull);
    },
  );
}
