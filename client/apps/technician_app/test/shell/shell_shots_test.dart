/// Real-font golden screenshots of the Torque shell (T1): dock at 390
/// (incl. RTL + 200%), dock at 768. Rail (>=900) is covered by behaviour
/// tests. The sync pill shows 3 queued from the fake queue fixture.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/shell/technician_shell.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_providers.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/storage_lifecycle.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../auth/support/auth_sample.dart';

const _strings = <String, String>{
  'technicianBayTitle': 'Bay',
  'technicianProfileTitle': 'Profile',
  'technicianSyncTitle': 'Sync',
  'technicianSyncPendingCount': '{count} waiting to sync',
  'technicianSyncConflictsCount': '{count} conflicts',
  'technicianSyncStateSyncing': 'Syncing',
  'technicianSyncOffline': 'Offline',
  'jobsCreateCta': 'Create job',
};

Future<void> _shot(
  WidgetTester tester, {
  required String name,
  required double width,
  required double height,
  bool rtl = false,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/jobs',
    routes: [
      ShellRoute(
        builder: (context, state, child) => TechnicianShell(
          index: state.uri.path.startsWith('/profile') ? 1 : 0,
          now: DateTime.utc(2026, 3, 12, 6, 15),
        ),
        routes: [
          GoRoute(path: '/jobs', builder: (_, _) => const SizedBox()),
          GoRoute(path: '/profile', builder: (_, _) => const SizedBox()),
        ],
      ),
      GoRoute(
        path: '/sync',
        builder: (_, _) => const Scaffold(body: Text('SYNC_PAGE')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(() => FakeSignInController()),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
        syncQueueStatusProvider.overrideWith(
          (ref) async =>
              const SyncQueueStatus(pending: 3, failed: 0, conflicts: 0),
        ),
        // T-05: the storage indicator reads the offline DB, which has no
        // path_provider in widget tests; no pressure here.
        storageUsageProvider.overrideWith(
          (ref) async => const StorageUsage(usedBytes: 0, limitBytes: 0),
        ),
        pendingOperationsProvider.overrideWith((ref) async => const []),
        allTechnicianConflictsProvider.overrideWith(
          (ref) async => const <SyncConflictRecord>[],
        ),
        // JC-06 bay extensions: no template prefetch and no local jobs here;
        // the shell golden only covers the dock/rail.
        selfServiceTemplatesProvider.overrideWith((ref) async => const []),
        localJobsProvider.overrideWith((ref) async => const []),
        statusesProvider('job').overrideWith((ref) async => const []),
        technicianJobPageProvider.overrideWith(
          (ref, query) async => JobSummaryPage(
            items: const [],
            page: 0,
            size: query.size,
            total: 0,
            totalPages: 1,
          ),
        ),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_strings),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
          locale: Locale(rtl ? 'ar' : 'en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          routerConfig: router,
          builder: (context, child) => Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('screenshots/$name.png'),
  );
}

void main() {
  testWidgets('shell_390', (tester) async {
    await _shot(tester, name: 'shell_390', width: 390, height: 844);
  });

  testWidgets('shell_390_rtl', (tester) async {
    await _shot(
      tester,
      name: 'shell_390_rtl',
      width: 390,
      height: 844,
      rtl: true,
    );
  });

  testWidgets('shell_390_200', (tester) async {
    await _shot(
      tester,
      name: 'shell_390_200',
      width: 390,
      height: 844,
      scale: 2.0,
    );
  });

  testWidgets('shell_768', (tester) async {
    await _shot(tester, name: 'shell_768', width: 768, height: 1024);
  });
}
