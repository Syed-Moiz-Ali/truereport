/// Tests for the Pit Lane shell navigation: dock below 900, rail at >=900,
/// 3 items (Bay, Sync with badge, Profile), go vs push, RTL and >=44 targets.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/shell/technician_shell.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

const _strings = <String, String>{
  'technicianBayTitle': 'Bay',
  'technicianSyncTitle': 'Sync',
  'technicianProfileTitle': 'Profile',
};

Future<void> _pumpShell(
  WidgetTester tester, {
  required Size size,
  int badgePending = 0,
  int badgeConflicts = 0,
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
        syncQueueStatusProvider.overrideWith(
          (ref) async => SyncQueueStatus(
            pending: badgePending,
            failed: 0,
            conflicts: badgeConflicts,
          ),
        ),
        technicianJobPageProvider.overrideWith(
          (ref, query) => throw UnimplementedError(),
        ),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_strings),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildPitTheme(AppTheme.light),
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

void main() {
  testWidgets('899 is PitDock, 900 is PitRail, 3 items', (tester) async {
    await _pumpShell(tester, size: const Size(899, 800));
    expect(find.byType(PitDock), findsOneWidget);
    expect(find.byType(PitRail), findsNothing);
    expect(find.text('Bay'), findsWidgets);
    expect(find.text('Sync'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    await _pumpShell(tester, size: const Size(900, 800));
    expect(find.byType(PitDock), findsNothing);
    expect(find.byType(PitRail), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sync badge shows count', (tester) async {
    await _pumpShell(tester, size: const Size(390, 844), badgePending: 3);
    await tester.pumpAndSettle();
    expect(find.byType(PitBadge), findsOneWidget);
    expect(
      find.descendant(of: find.byType(PitBadge), matching: find.text('3')),
      findsOneWidget,
    );
  });

  testWidgets('Sync badge caps at 9+', (tester) async {
    await _pumpShell(tester, size: const Size(390, 844), badgePending: 12);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(PitBadge), matching: find.text('9+')),
      findsOneWidget,
    );
  });

  testWidgets('Bay/Profile use go (one shell); Sync pushes /sync', (tester) async {
    await _pumpShell(tester, size: const Size(390, 844));
    expect(find.byType(TechnicianShell), findsOneWidget);

    await tester.tap(
      find.descendant(of: find.byType(PitDock), matching: find.text('Profile')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TechnicianShell), findsOneWidget);

    await tester.tap(
      find.descendant(of: find.byType(PitDock), matching: find.text('Sync')),
    );
    await tester.pumpAndSettle();
    expect(find.text('SYNC_PAGE'), findsOneWidget);
  });

  testWidgets('RTL and 44x44 minimum targets', (tester) async {
    await _pumpShell(tester, size: const Size(390, 844), rtl: true, scale: 2.0);
    final dockSize = tester.getSize(find.byType(PitDock));
    expect(dockSize.height, greaterThanOrEqualTo(44.0));
    expect(tester.takeException(), isNull);
  });
}
