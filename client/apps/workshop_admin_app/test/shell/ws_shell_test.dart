import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';

import '../support/overrides.dart';

void main() {
  Future<({ProviderContainer container})> mountRouterApp(
    WidgetTester tester, {
    required Size size,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final container = ProviderContainer(overrides: workshopOverrides());
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      container.dispose();
    });
    final router = container.read(adminRouterProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(const <String, String>{}),
          child: MaterialApp.router(
            theme: AppTheme.build(),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (container: container);
  }

  testWidgets('renders left rail at 1024 and bottom dock at 767', (
    tester,
  ) async {
    await mountRouterApp(tester, size: const Size(1024, 900));
    expect(find.byKey(const Key('workshop-language')), findsOneWidget);
    expect(find.byKey(const Key('workshop-rail-signout')), findsOneWidget);
    expect(find.byKey(const Key('workshop-tab-overview')), findsOneWidget);

    tester.view.physicalSize = const Size(767, 900);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workshop-language')), findsNothing);
    expect(find.byKey(const Key('workshop-rail-signout')), findsNothing);
    expect(find.byKey(const Key('workshop-tab-overview')), findsOneWidget);
  });

  testWidgets('tab taps update the route and bell opens /workshop/notifications', (
    tester,
  ) async {
    final mounted = await mountRouterApp(tester, size: const Size(1024, 900));
    final router = mounted.container.read(adminRouterProvider);

    expect(
      router.routeInformationProvider.value.uri.path,
      WorkshopSection.overview.location,
    );

    await tester.tap(find.byKey(const Key('workshop-tab-settings')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      WorkshopSection.settings.location,
    );

    await tester.tap(find.byKey(const Key('workshop-notifications')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/notifications',
    );
  });

  testWidgets('account menu signs out and returns to /signin', (tester) async {
    final mounted = await mountRouterApp(tester, size: const Size(768, 900));
    final router = mounted.container.read(adminRouterProvider);

    await tester.tap(find.byKey(const Key('workshop-account-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workshop-menu-signout')));
    await tester.pumpAndSettle();

    expect(router.routeInformationProvider.value.uri.path, '/signin');
  });

  testWidgets('section title appears once in the page at 1440 (not duplicated in top strip)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final container = ProviderContainer(overrides: workshopOverrides());
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      container.dispose();
    });
    final router = container.read(adminRouterProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(const <String, String>{
            'dashboardTab': 'Overview',
            'jobsTab': 'Jobs',
            'staffTab': 'Staff',
            'templatesTab': 'Templates',
            'settings': 'Settings',
          }),
          child: MaterialApp.router(
            theme: AppTheme.build(),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Once in the rail item, once in the Overview H1 — never a third time in the top strip.
    expect(find.text('Overview'), findsNWidgets(2));
  });
}
