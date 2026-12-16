/// M1-07 / P-G3: the platform shell is hoisted to a router ShellRoute.
///
/// One shell instance serves every console route (the rail element survives
/// navigation), deep links land inside it, and the redirect contract is
/// unchanged. M2-04 sub-role gating rides the same nav predicates.
library;

import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/master_library/option_sets_page.dart';
import 'package:platform_admin_app/src/features/profile/profile_page.dart';
import 'package:platform_admin_app/src/features/workshops/workshops_screen.dart';
import 'package:platform_admin_app/src/platform_router.dart';
import 'package:platform_admin_app/src/ui/pt_shell.dart';

import 'support/overrides.dart';

Future<GoRouter> _pumpRouter(WidgetTester tester, {Session? session}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: platformScreenOverrides(
      session: session ?? fixturePlatformSession,
    ),
  );
  addTearDown(container.dispose);
  final router = container.read(platformRouterProvider);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(),
        child: MaterialApp.router(
          theme: platformTheme(),
          routerConfig: router,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('one shell instance survives navigation across routes', (
    tester,
  ) async {
    final router = await _pumpRouter(tester);
    router.go('/dashboard');
    await tester.pumpAndSettle();

    expect(find.byType(PtShell), findsOneWidget);
    final rail = tester.element(find.byKey(const Key('pt-shell-rail')));

    for (final location in <String>[
      '/workshops',
      '/profile',
      '/audit-log',
      '/dashboard',
    ]) {
      router.go(location);
      await tester.pumpAndSettle();
      expect(find.byType(PtShell), findsOneWidget, reason: location);
      expect(
        identical(rail, tester.element(find.byKey(const Key('pt-shell-rail')))),
        isTrue,
        reason: 'shell was rebuilt at $location',
      );
    }
  });

  testWidgets('deep links land inside the shell', (tester) async {
    final router = await _pumpRouter(tester);
    final cases = <String, Finder>{
      '/workshops': find.byType(WorkshopsScreen),
      '/profile': find.byType(ProfilePage),
      '/checklist/option-sets': find.byType(OptionSetsPage),
    };

    for (final entry in cases.entries) {
      router.go(entry.key);
      await tester.pumpAndSettle();
      expect(entry.value, findsOneWidget, reason: entry.key);
      expect(
        find.byKey(const Key('pt-shell-rail')),
        findsOneWidget,
        reason: entry.key,
      );
    }
  });

  testWidgets('redirects keep their contract inside the shell', (tester) async {
    final router = await _pumpRouter(tester);

    router.go('/configuration');
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/checklist/option-sets',
    );
    expect(
      router.routeInformationProvider.value.uri.queryParameters['tab'],
      'statuses',
    );
    expect(find.byType(OptionSetsPage), findsOneWidget);
    expect(find.byKey(const Key('pt-shell-rail')), findsOneWidget);

    router.go('/configuration/transitions');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/profile');
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.byKey(const Key('pt-shell-rail')), findsOneWidget);
  });

  testWidgets('sub-role predicates hide write destinations in the shell', (
    tester,
  ) async {
    final router = await _pumpRouter(
      tester,
      session: platformSessionWithSubRole('PLATFORM_SUPPORT_RO'),
    );
    router.go('/dashboard');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('nav-dashboard')), findsOneWidget);
    expect(find.byKey(const Key('nav-workshops')), findsOneWidget);
    expect(find.byKey(const Key('nav-settings')), findsOneWidget);
    expect(find.byKey(const Key('nav-checklist')), findsNothing);
    expect(find.byKey(const Key('nav-reports')), findsNothing);

    // The guard uses the same predicates: a hidden destination is also
    // unreachable, and the deep link is sent back to the dashboard.
    router.go('/checklist/items');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/dashboard');
  });
}
