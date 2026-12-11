/// Widget tests for the Torque notification inbox (T7), driving the
/// real TechnicianInboxController through a fake API.
library;

import 'dart:async';
import 'dart:convert';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/profile/inbox_format.dart';
import 'package:technician_app/src/features/profile/notification_inbox_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

class _FakeTechnicianApi implements TechnicianApi {
  _FakeTechnicianApi({required this.allRows, this.gate});

  List<Map<String, dynamic>> allRows;
  Completer<NotificationPage>? gate;
  Completer<NotificationPage>? pageGate;
  int pageFailuresRemaining = 0;
  final List<String> readCalls = [];
  final List<int> requestedPages = [];

  @override
  Future<NotificationPage> notificationsPage({
    bool unreadOnly = false,
    int page = 0,
    int size = 25,
  }) async {
    requestedPages.add(page);
    final pendingGate = gate;
    if (pendingGate != null) {
      gate = null;
      return pendingGate.future;
    }
    final pendingPageGate = pageGate;
    if (page > 0 && pendingPageGate != null) {
      pageGate = null;
      return pendingPageGate.future;
    }
    if (pageFailuresRemaining > 0 && page > 0) {
      pageFailuresRemaining--;
      throw Exception('network');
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
  'jobsNotificationsTab': 'Notifications',
  'technicianInboxUnread': '{count} unread',
  'technicianInboxEmpty': 'You\'re all caught up',
  'technicianInboxMarkRead': 'Mark read',
  'technicianMarkAllReadConfirm': 'Mark all unread notifications as read?',
  'technicianInboxOffline': 'Showing saved notifications. Connect to refresh.',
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

Map<String, dynamic> _row(
  String id, {
  String type = 'JOB_ASSIGNED',
  bool unread = true,
  String createdAt = '2026-12-03T05:00:00Z',
  Map<String, dynamic> payload = const <String, dynamic>{},
}) => <String, dynamic>{
  'id': id,
  'type': type,
  'readAt': unread ? null : '2026-12-03T06:00:00Z',
  'createdAt': createdAt,
  'payloadJson': jsonEncode(payload),
};

Future<void> _pumpInbox(
  WidgetTester tester, {
  required _FakeTechnicianApi api,
  bool online = true,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  List<String>? navigated,
  bool settle = true,
}) async {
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
          navigated?.add('/jobs/${state.pathParameters['id']}');
          return const Scaffold(body: Text('Job route'));
        },
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        technicianApiProvider.overrideWithValue(api),
        connectivityProvider.overrideWith((ref) => Stream.value(online)),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        routerConfig: router,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
    setRemoteEnglish(_bundle);
  });

  testWidgets('rows render labels, absolute time, unread dot; tap marks read', (
    tester,
  ) async {
    final api = _FakeTechnicianApi(
      allRows: [
        _row(
          'n1',
          type: 'JOB_REJECTED',
          payload: const {
            'jobId': 'job-1',
            'reference': 'QA-ONLY',
            'reason': 'Confirm oil reading',
          },
        ),
        _row(
          'n2',
          type: 'COMPLETELY_UNKNOWN_TYPE',
          unread: false,
          createdAt: '2026-12-03T06:00:00Z',
          payload: const {'reference': 'AUD-99'},
        ),
      ],
    );
    final navigated = <String>[];
    await _pumpInbox(tester, api: api, navigated: navigated);

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Inspection changes requested'), findsOneWidget);
    expect(find.text('Notification'), findsOneWidget);
    expect(find.textContaining('Confirm oil reading'), findsOneWidget);
    expect(find.textContaining('GST'), findsNothing);
    expect(find.textContaining('COMPLETELY_UNKNOWN_TYPE'), findsNothing);
    // Absolute Dubai wall time: 05:00Z -> 09:00 GST wall, shown as-is.
    expect(find.text('Thu 3 Dec · 09:00'), findsOneWidget);
    expect(find.byKey(const Key('inbox-unread-dot-n1')), findsOneWidget);
    expect(find.byKey(const Key('inbox-unread-dot-n2')), findsNothing);

    // Tap marks read and opens nothing (no detail screen exists).
    await tester.tap(find.byKey(const Key('inbox-row-n1')));
    await tester.pumpAndSettle();
    expect(api.readCalls, ['n1']);
    expect(navigated, isEmpty);
    expect(find.byKey(const Key('inbox-unread-dot-n1')), findsNothing);
  });

  testWidgets('mark all read at <=3 applies directly, then disables', (
    tester,
  ) async {
    final api = _FakeTechnicianApi(
      allRows: [
        _row('n1'),
        _row('n2', createdAt: '2026-12-03T06:00:00Z'),
      ],
    );
    await _pumpInbox(tester, api: api);

    await tester.tap(find.byKey(const Key('inbox-mark-all-read')));
    await tester.pumpAndSettle();

    expect(api.readCalls, ['n1', 'n2']);
    expect(find.byKey(const Key('inbox-mark-all-confirm')), findsNothing);
    expect(find.byKey(const Key('inbox-unread-dot-n1')), findsNothing);

    // Disabled at zero unread: a second tap does nothing.
    await tester.tap(find.byKey(const Key('inbox-mark-all-read')));
    await tester.pumpAndSettle();
    expect(api.readCalls, ['n1', 'n2']);
  });

  testWidgets('mark all read above 3 confirms first; cancel keeps', (
    tester,
  ) async {
    final api = _FakeTechnicianApi(
      allRows: [
        for (var i = 1; i <= 4; i++)
          _row('n$i', createdAt: '2026-12-03T0$i:00:00Z'),
      ],
    );
    await _pumpInbox(tester, api: api);

    await tester.ensureVisible(find.byKey(const Key('inbox-mark-all-read')));
    await tester.tap(find.byKey(const Key('inbox-mark-all-read')));
    await tester.pumpAndSettle();
    expect(find.text('Mark all unread notifications as read?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('inbox-mark-all-cancel')));
    await tester.pumpAndSettle();
    expect(api.readCalls, isEmpty);

    await tester.ensureVisible(find.byKey(const Key('inbox-mark-all-read')));
    await tester.tap(find.byKey(const Key('inbox-mark-all-read')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inbox-mark-all-confirm')));
    await tester.pumpAndSettle();

    expect(api.readCalls, ['n1', 'n2', 'n3', 'n4']);
    expect(find.byKey(const Key('inbox-unread-dot-n1')), findsNothing);
  });

  testWidgets('scroll load-more appends the next page', (tester) async {
    final api = _FakeTechnicianApi(
      allRows: [
        for (var i = 0; i < 30; i++)
          _row('n$i', unread: false, payload: {'reference': 'R$i'}),
      ],
    );
    await _pumpInbox(tester, api: api);

    expect(find.textContaining('R0'), findsOneWidget);
    expect(find.textContaining('R29'), findsNothing);

    await tester.dragUntilVisible(
      find.textContaining('R29'),
      find.byType(Scrollable).first,
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();

    expect(api.requestedPages, contains(1));
    expect(find.textContaining('R29'), findsOneWidget);
  });

  testWidgets('load-more failure shows a retry row', (tester) async {
    final api = _FakeTechnicianApi(
      allRows: [
        for (var i = 0; i < 30; i++)
          _row('n$i', unread: false, payload: {'reference': 'R$i'}),
      ],
    )..pageFailuresRemaining = 99;
    await _pumpInbox(tester, api: api);

    await tester.dragUntilVisible(
      find.byKey(const Key('inbox-load-more-error')),
      find.byType(Scrollable).first,
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inbox-load-more-error')), findsOneWidget);

    api.pageFailuresRemaining = 0;
    await tester.tap(find.byKey(const Key('inbox-load-more-error')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.textContaining('R29'),
      find.byType(Scrollable).first,
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('R29'), findsOneWidget);
    expect(find.byKey(const Key('inbox-load-more-error')), findsNothing);
  });

  testWidgets('loading skeleton, error retry, empty, offline note', (
    tester,
  ) async {
    final gate = Completer<NotificationPage>();
    final api = _FakeTechnicianApi(allRows: const [], gate: gate);
    await _pumpInbox(tester, api: api, settle: false);
    // The gate is consumed by the first build; settle is impossible
    // while gated, so assert on a plain pump instead.
    expect(find.byType(TorqueSkeleton), findsWidgets);

    gate.completeError(Exception('db'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(TorqueError), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('You\'re all caught up'), findsOneWidget);
    expect(find.byKey(const Key('inbox-empty-back')), findsOneWidget);
  });

  testWidgets('pull-to-refresh refetches the first page', (tester) async {
    final api = _FakeTechnicianApi(allRows: [_row('n1')]);
    await _pumpInbox(tester, api: api);
    expect(api.requestedPages, [0]);

    await tester.dragFrom(const Offset(200, 200), const Offset(0, 420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(api.requestedPages.where((page) => page == 0).length, 2);
  });

  testWidgets('load-more skeleton footer while page 2 is in flight', (
    tester,
  ) async {
    final rows = [
      for (var i = 0; i < 30; i++)
        _row('n$i', unread: false, payload: {'reference': 'R$i'}),
    ];
    final pageGate = Completer<NotificationPage>();
    final api = _FakeTechnicianApi(allRows: rows)..pageGate = pageGate;
    await _pumpInbox(tester, api: api);

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('inbox-loading-more')), findsOneWidget);

    pageGate.complete(
      NotificationPage(
        items: rows.sublist(25),
        page: 1,
        size: 25,
        total: 30,
        totalPages: 2,
        unread: 0,
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.textContaining('R29'),
      find.byType(Scrollable).first,
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('R29'), findsOneWidget);
  });

  testWidgets('offline note shows saved-rows message', (tester) async {
    final api = _FakeTechnicianApi(allRows: [_row('n1')]);
    await _pumpInbox(tester, api: api, online: false);
    expect(find.byKey(const Key('inbox-offline-note')), findsOneWidget);
    expect(find.textContaining('Connect to refresh'), findsOneWidget);
  });

  testWidgets('RTL and 200% render without overflow', (tester) async {
    final api = _FakeTechnicianApi(allRows: [_row('n1')]);
    await _pumpInbox(
      tester,
      api: api,
      locale: const Locale('ar'),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('inbox-row-n1')), findsOneWidget);
  });

  test('view model maps the server row once, time cannot drift', () {
    final vm = inboxViewModelOf(
      _row(
        'n9',
        type: 'JOB_REJECTED',
        payload: const {'reference': 'R-9', 'reason': 'Check brakes'},
      ),
      UiStrings.fromMessages(_bundle),
      'en',
    );
    expect(vm.id, 'n9');
    expect(vm.title, 'Inspection changes requested');
    expect(vm.body, 'R-9 · Check brakes');
    expect(vm.unread, isTrue);
    // Absolute label is a pure function of the served timestamp:
    // repeated mapping at any later "now" yields the same string.
    final again = inboxViewModelOf(
      _row(
        'n9',
        type: 'JOB_REJECTED',
        payload: const {'reference': 'R-9', 'reason': 'Check brakes'},
      ),
      UiStrings.fromMessages(_bundle),
      'en',
    );
    expect(again.timeLabel, vm.timeLabel);
    expect(vm.timeLabel, 'Thu 3 Dec · 09:00');
  });
}
