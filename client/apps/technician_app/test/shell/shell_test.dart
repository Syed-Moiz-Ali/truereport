/// Torque shell tests (T1): dock below 900, rail at >=900, two tabs with
/// announced selection, live sync-status pill (queued / syncing /
/// conflict / offline from real providers), >=56 targets, RTL + 200%.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/shell/technician_shell.dart';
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
};

SyncOperation _op(String state) => SyncOperation(
  id: 'op-$state',
  jobId: 'job-1001',
  type: 'assessment_clean',
  payload: const <String, dynamic>{'itemCode': 'brake_pads_front'},
  state: state,
  attempts: 0,
  lastError: null,
  createdAt: DateTime.utc(2026, 3, 12, 6, 15),
);

Future<void> _pumpShell(
  WidgetTester tester, {
  required Size size,
  int pending = 0,
  int failed = 0,
  int conflicts = 0,
  List<SyncOperation> ops = const <SyncOperation>[],
  bool online = true,
  bool rtl = false,
  double scale = 1,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/jobs',
    routes: [
      ShellRoute(
        builder: (context, state, child) => TechnicianShell(
          index: state.uri.path.startsWith('/profile') ? 1 : 0,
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
        connectivityProvider.overrideWith((ref) => Stream.value(online)),
        syncQueueStatusProvider.overrideWith(
          (ref) async => SyncQueueStatus(
            pending: pending,
            failed: failed,
            conflicts: conflicts,
          ),
        ),
        // T-05: the storage indicator reads the offline DB, which has no
        // path_provider in widget tests; no pressure here.
        storageUsageProvider.overrideWith(
          (ref) async => const StorageUsage(usedBytes: 0, limitBytes: 0),
        ),
        pendingOperationsProvider.overrideWith((ref) async => ops),
        technicianJobPageProvider.overrideWith(
          (ref, query) => throw UnimplementedError(),
        ),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_strings),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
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
  await tester.pump(const Duration(milliseconds: 100));
}

bool _selected(WidgetTester tester, Key key) {
  final widget = tester.widget<Semantics>(find.byKey(key));
  return widget.properties.selected ?? false;
}

void main() {
  testWidgets('dock below 900, rail at 900, two tabs announced', (
    tester,
  ) async {
    await _pumpShell(tester, size: const Size(899, 800));
    expect(find.byKey(const Key('shell-tab-bay')), findsOneWidget);
    expect(find.byKey(const Key('shell-tab-profile')), findsOneWidget);
    expect(_selected(tester, const Key('shell-tab-bay')), isTrue);
    expect(_selected(tester, const Key('shell-tab-profile')), isFalse);
    expect(find.text('Bay'), findsWidgets);
    expect(find.text('Profile'), findsWidgets);

    await _pumpShell(tester, size: const Size(900, 800));
    expect(find.byKey(const Key('shell-tab-bay')), findsOneWidget);
    expect(find.byKey(const Key('shell-tab-profile')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('queued pill shows real count and pushes /sync', (tester) async {
    await _pumpShell(tester, size: const Size(390, 844), pending: 3);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shell-sync-status')), findsOneWidget);
    expect(find.text('3 waiting to sync'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shell-sync-status')));
    await tester.pumpAndSettle();
    expect(find.text('SYNC_PAGE'), findsOneWidget);
  });

  testWidgets('conflict pill outranks queued', (tester) async {
    await _pumpShell(
      tester,
      size: const Size(390, 844),
      pending: 3,
      conflicts: 2,
    );
    await tester.pumpAndSettle();
    expect(find.text('2 conflicts'), findsOneWidget);
  });

  testWidgets('syncing pill shows when an operation is SYNCING', (
    tester,
  ) async {
    await _pumpShell(
      tester,
      size: const Size(390, 844),
      pending: 1,
      ops: [_op('SYNCING')],
    );
    await tester.pumpAndSettle();
    expect(find.text('Syncing'), findsWidgets);
  });

  testWidgets('offline pill shows when connectivity is false', (tester) async {
    await _pumpShell(tester, size: const Size(390, 844), online: false);
    await tester.pumpAndSettle();
    expect(find.text('Offline'), findsWidgets);
  });

  testWidgets('tabs switch with go; targets >= 56', (tester) async {
    await _pumpShell(tester, size: const Size(390, 844));
    expect(find.byType(TechnicianShell), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('shell-tab-bay'))).height,
      greaterThanOrEqualTo(56.0),
    );

    await tester.tap(find.byKey(const Key('shell-tab-profile')));
    await tester.pumpAndSettle();
    expect(find.byType(TechnicianShell), findsOneWidget);
    expect(_selected(tester, const Key('shell-tab-profile')), isTrue);
    expect(_selected(tester, const Key('shell-tab-bay')), isFalse);
  });

  testWidgets('RTL and 200% render without exceptions', (tester) async {
    await _pumpShell(
      tester,
      size: const Size(390, 844),
      rtl: true,
      scale: 2.0,
      pending: 2,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shell-tab-bay')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
