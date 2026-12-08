import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/profile/inbox_view.dart';
import 'package:technician_app/src/features/profile/notification_inbox_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

class _FakeTechnicianApi implements TechnicianApi {
  _FakeTechnicianApi({
    required this.allRows,
    this.gate,
  });

  List<Map<String, dynamic>> allRows;
  Completer<NotificationPage>? gate;
  final List<String> readCalls = [];
  final List<int> requestedPages = [];

  @override
  Future<NotificationPage> notificationsPage({
    bool unreadOnly = false,
    int page = 0,
    int size = 25,
  }) async {
    requestedPages.add(page);
    if (gate != null) {
      return gate!.future;
    }
    final filtered = unreadOnly
        ? allRows.where((r) => r['readAt'] == null).toList(growable: false)
        : allRows;
    final start = page * size;
    final end = (start + size).clamp(0, filtered.length);
    final slice = start >= filtered.length
        ? const <Map<String, dynamic>>[]
        : filtered.sublist(start, end);
    final unread = allRows.where((r) => r['readAt'] == null).length;
    final totalPages = filtered.isEmpty ? 0 : (filtered.length / size).ceil();
    return NotificationPage(
      items: slice,
      page: page,
      size: size,
      total: filtered.length,
      totalPages: totalPages,
      unread: unread,
    );
  }

  @override
  Future<Map<String, dynamic>> markNotificationRead(String id) async {
    readCalls.add(id);
    allRows = allRows
        .map(
          (row) => (row['id'] ?? '').toString() == id
              ? <String, dynamic>{...row, 'readAt': '2026-12-07T10:00:00Z'}
              : row,
        )
        .toList(growable: false);
    return allRows.firstWhere((row) => (row['id'] ?? '').toString() == id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

const Map<String, String> _bundle = <String, String>{
  'technicianInboxTitle': 'Inbox',
  'technicianInboxUnread': '{count} unread',
  'technicianInboxEmpty': 'You\'re all caught up',
  'technicianInboxMarkRead': 'Mark read',
  'technicianInboxOffline':
      'Showing saved notifications. Connect to refresh.',
  'technicianInboxFallbackTitle': 'Notification',
  'technicianInboxTodayAt': 'Today, {time}',
  'technicianInboxHoursAgo': '{count}h ago',
  'technicianInboxMinutesAgo': '{count}m ago',
  'technicianInboxJustNow': 'Just now',
  'technicianInboxLoadMore': 'Load more',
  'notification.JOB_REJECTED': 'Inspection changes requested',
  'notification.JOB_ASSIGNED': 'Inspection assigned',
  'commonBack': 'Back',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
};

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
    setRemoteEnglish(_bundle);
  });

  testWidgets(
    'inbox renders localized type labels, workshop time without GST, unread dot, mark-read, and job tap',
    (tester) async {
      final rows = [
        <String, dynamic>{
          'id': 'n1',
          'type': 'JOB_REJECTED',
          'readAt': null,
          'createdAt': '2026-12-03T05:00:00Z',
          'payloadJson':
              '{"jobId":"job-1","reference":"QA-ONLY","reason":"Confirm oil reading"}',
        },
        <String, dynamic>{
          'id': 'n2',
          'type': 'COMPLETELY_UNKNOWN_TYPE',
          'readAt': '2026-12-03T06:00:00Z',
          'createdAt': '2026-12-03T06:00:00Z',
          'payloadJson': '{"reference":"AUD-99"}',
        },
      ];
      final api = _FakeTechnicianApi(allRows: rows);
      final pushed = <String>[];

      final router = GoRouter(
        initialLocation: '/inbox',
        routes: [
          GoRoute(
            path: '/inbox',
            builder: (context, state) => const NotificationInboxPage(),
          ),
          GoRoute(
            path: '/jobs/:id',
            builder: (context, state) {
              pushed.add('/jobs/${state.pathParameters['id']}');
              return const Scaffold(body: Text('Job route'));
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            technicianApiProvider.overrideWithValue(api),
            connectivityProvider.overrideWith((ref) => Stream.value(true)),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Inbox'), findsOneWidget);
      expect(find.text('1 unread'), findsOneWidget);
      expect(find.text('Inspection changes requested'), findsOneWidget);
      expect(find.text('Notification'), findsOneWidget);
      expect(find.textContaining('Confirm oil reading'), findsOneWidget);
      expect(find.textContaining('GST'), findsNothing);
      expect(find.textContaining('COMPLETELY_UNKNOWN_TYPE'), findsNothing);
      expect(find.textContaining('COMPLETELY UNKNOWN TYPE'), findsNothing);
      expect(find.byKey(const Key('inbox-unread-dot-n1')), findsOneWidget);
      expect(find.byKey(const Key('inbox-unread-dot-n2')), findsNothing);
      expect(
        tester.getSize(find.byKey(const Key('inbox-mark-read-n1'))).width,
        greaterThanOrEqualTo(44),
      );

      // Mark read updates provider & unread count.
      await tester.tap(find.byKey(const Key('inbox-mark-read-n1')));
      await tester.pumpAndSettle();
      expect(api.readCalls, ['n1']);
      expect(find.text('1 unread'), findsNothing);

      // Tap row with jobId pushes /jobs/job-1.
      await tester.tap(find.byKey(const Key('inbox-row-n1')));
      await tester.pumpAndSettle();
      expect(pushed, ['/jobs/job-1']);
    },
  );

  testWidgets('inbox loading, error retry, empty, offline, RTL, 200%, 1440', (
    tester,
  ) async {
    final gate = Completer<NotificationPage>();
    final api = _FakeTechnicianApi(allRows: const [], gate: gate);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          technicianApiProvider.overrideWithValue(api),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const NotificationInboxPage(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(PitSkeleton), findsWidgets);

    gate.completeError(Exception('net'));
    await tester.pumpAndSettle();
    expect(find.byType(PitError), findsOneWidget);

    api.gate = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inbox-empty')), findsOneWidget);
    expect(find.text("You're all caught up"), findsOneWidget);

    // Offline with cached list + RTL + 200% + 1440 maxWidth 760.
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [
          connectivityProvider.overrideWith((ref) => Stream.value(false)),
          technicianInboxProvider.overrideWithBuild(
            (ref, _) async => const NotificationInboxState(
              items: [
                {
                  'id': 'n1',
                  'type': 'JOB_ASSIGNED',
                  'readAt': null,
                  'createdAt': '2026-12-03T05:00:00Z',
                  'payloadJson': '{"reference":"AUD-1"}',
                },
              ],
              page: 0,
              size: 25,
              total: 1,
              totalPages: 1,
              unread: 1,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('ar'),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: const NotificationInboxPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('inbox-offline-note')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('inbox-row-n1'))).width,
      lessThanOrEqualTo(InboxView.maxWidth),
    );
  });

  testWidgets('inbox paginates 57 items (25 -> 50 -> 57) and shares envelope unread count', (
    tester,
  ) async {
    final rows = List<Map<String, dynamic>>.generate(
      57,
      (i) => <String, dynamic>{
        'id': 'n-${i + 1}',
        'type': 'JOB_ASSIGNED',
        'readAt': i < 30 ? null : '2026-12-03T06:00:00Z',
        'createdAt': '2026-12-03T05:00:00Z',
        'payloadJson': '{"reference":"AUD-${i + 1}"}',
      },
    );
    final api = _FakeTechnicianApi(allRows: rows);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          technicianApiProvider.overrideWithValue(api),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Consumer(
            builder: (context, ref, _) {
              final sharedUnread = ref.watch(
                technicianUnreadNotificationsCountProvider,
              );
              return Stack(
                children: [
                  const NotificationInboxPage(),
                  Text('profile-unread:$sharedUnread'),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(api.requestedPages, [0]);
    expect(find.text('30 unread'), findsOneWidget);
    expect(find.text('profile-unread:30'), findsOneWidget);
    expect(find.byKey(const Key('inbox-row-n-1')), findsOneWidget);
    expect(find.byKey(const Key('inbox-row-n-26')), findsNothing);
    expect(find.byKey(const Key('inbox-load-more')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('inbox-load-more')),
      400,
    );
    await tester.tap(find.byKey(const Key('inbox-load-more')));
    await tester.pumpAndSettle();

    expect(api.requestedPages, [0, 1]);
    expect(find.byKey(const Key('inbox-row-n-26')), findsOneWidget);
    expect(find.byKey(const Key('inbox-row-n-51')), findsNothing);
    expect(find.byKey(const Key('inbox-load-more')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('inbox-load-more')),
      400,
    );
    await tester.tap(find.byKey(const Key('inbox-load-more')));
    await tester.pumpAndSettle();

    expect(api.requestedPages, [0, 1, 2]);
    expect(find.byKey(const Key('inbox-row-n-57')), findsOneWidget);
    expect(find.byKey(const Key('inbox-load-more')), findsNothing);

    // Mark first item read -> unread drops from 30 to 29 across Inbox & Profile.
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 5000),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inbox-mark-read-n-1')));
    await tester.pumpAndSettle();
    expect(find.text('29 unread'), findsOneWidget);
    expect(find.text('profile-unread:29'), findsOneWidget);
  });
}
