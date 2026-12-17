import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/jobs/record/job_record_page.dart';
import 'package:workshop_admin_app/src/ui/ws_shell.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import 'support/overrides.dart';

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
  test('every dock tab resolves to its own route', () {
    final container = ProviderContainer(
      overrides: [authControllerProvider.overrideWith(_SignedIn.new)],
    );
    addTearDown(container.dispose);
    final router = container.read(adminRouterProvider);

    for (final section in WorkshopSection.values) {
      final match = router.configuration.findMatch(Uri.parse(section.location));
      expect(match.isError, isFalse, reason: section.location);
      expect(match.matches.last.matchedLocation, section.location);
    }
  });

  test('an unknown workshop section is not matched', () {
    final container = ProviderContainer(
      overrides: [authControllerProvider.overrideWith(_SignedIn.new)],
    );
    addTearDown(container.dispose);
    final router = container.read(adminRouterProvider);

    final match = router.configuration.findMatch(
      Uri.parse('/workshop/no-such-section'),
    );
    expect(match.isError, isTrue);
  });

  // M4-06: the settings split adds sections inside the page, not new paths,
  // so every old settings link keeps resolving - including the billing child.
  test('legacy settings paths still match (no 404)', () {
    final container = ProviderContainer(
      overrides: [authControllerProvider.overrideWith(_SignedIn.new)],
    );
    addTearDown(container.dispose);
    final router = container.read(adminRouterProvider);

    for (final path in <String>[
      '/workshop/settings',
      '/workshop/settings/billing',
    ]) {
      final match = router.configuration.findMatch(Uri.parse(path));
      expect(match.isError, isFalse, reason: path);
      expect(match.matches.last.matchedLocation, path);
    }
  });

  test('slug parsing falls back to Overview', () {
    expect(WorkshopSection.fromSlug('jobs'), WorkshopSection.jobs);
    expect(WorkshopSection.fromSlug('settings'), WorkshopSection.settings);
    expect(WorkshopSection.fromSlug(null), WorkshopSection.overview);
    expect(WorkshopSection.fromSlug('nope'), WorkshopSection.overview);
  });

  testWidgets('/workshop redirects to /workshop/overview', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: workshopOverrides(
        jobsOverride: cleanJobsProvider.overrideWith(
          (ref, key) async => fixturePendingJobs,
        ),
      ),
    );
    addTearDown(container.dispose);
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
    router.go('/workshop');
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      WorkshopSection.overview.location,
    );
  });

  testWidgets(
    'cold /workshop/jobs/:id renders JobRecordPage inside WsShell at 1440 and dock at 390',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          ...workshopOverrides(),
          cleanJobProvider('job-1')
              .overrideWith((ref) async => fixturePendingJobs.items.first),
        ],
      );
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
            child: MaterialApp.router(theme: wsTheme(), routerConfig: router),
          ),
        ),
      );
      router.go('/workshop/jobs/job-1');
      await tester.pumpAndSettle();

      expect(find.byType(JobRecordPage), findsOneWidget);
      expect(find.byType(WsShell), findsOneWidget);
      expect(find.byKey(const Key('workshop-rail-signout')), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        '/workshop/jobs/job-1',
      );

      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(find.byType(JobRecordPage), findsOneWidget);
      expect(find.byType(WsShell), findsOneWidget);
      expect(find.byKey(const Key('workshop-rail-signout')), findsNothing);

      await tester.tap(find.byKey(const Key('record-back')));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/workshop/jobs');
    },
  );

  testWidgets(
    'query params seed queue filter/search/page and Back from record returns to filtered queue',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final seenKeys = <String>[];
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          ...workshopOverrides(
            jobsOverride: cleanJobsProvider.overrideWith((ref, key) async {
              seenKeys.add(key);
              return JobPage(
                items: fixturePendingJobs.items,
                page: 1,
                size: 20,
                total: 25,
                totalPages: 2,
              );
            }),
          ),
          cleanJobProvider('job-1')
              .overrideWith((ref) async => fixturePendingJobs.items.first),
        ],
      );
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
              'jobsPageRange': '{start}–{end} of {total}',
            }),
            child: MaterialApp.router(theme: wsTheme(), routerConfig: router),
          ),
        ),
      );
      router.go('/workshop/jobs?status=PENDING_REVIEW&q=bmw&page=1');
      await tester.pumpAndSettle();

      expect(
        seenKeys,
        contains(
          cleanJobsKey(
            page: 1,
            size: 20,
            status: 'PENDING_REVIEW',
            search: 'bmw',
          ),
        ),
      );
      final searchField = tester.widget<TextField>(
        find.byKey(const Key('jobs-search')),
      );
      expect(searchField.controller?.text, 'bmw');
      expect(find.byKey(const Key('jobs-pager-range')), findsOneWidget);

      await tester.tap(find.byKey(const Key('job-job-1')));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        '/workshop/jobs/job-1',
      );

      await tester.tap(find.byKey(const Key('record-back')));
      await tester.pumpAndSettle();

      final backUri = router.routeInformationProvider.value.uri;
      expect(backUri.path, '/workshop/jobs');
      expect(backUri.queryParameters['status'], 'PENDING_REVIEW');
      expect(backUri.queryParameters['q'], 'bmw');
      expect(backUri.queryParameters['page'], '1');
    },
  );

  testWidgets('Overview hero links land on filtered queue', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: workshopOverrides(
        jobsOverride: cleanJobsProvider.overrideWith(
          (ref, key) async => fixturePendingJobs,
        ),
      ),
    );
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
          child: MaterialApp.router(theme: wsTheme(), routerConfig: router),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('overview-hero-pending')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/workshop/jobs?status=PENDING_REVIEW',
    );

    router.go('/workshop/overview');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('overview-hero-rejected')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/workshop/jobs?status=REJECTED',
    );
  });
}
