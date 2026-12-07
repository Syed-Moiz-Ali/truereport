import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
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
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

class _FakeApiClient implements ApiClient {
  final List<String> postedPaths = [];
  Object? postError;

  @override
  Future<dynamic> postDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async {
    if (postError != null) throw postError!;
    postedPaths.add(path);
    return <String, dynamic>{'ok': true};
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
      final api = _FakeApiClient();
      final pushed = <String>[];
      var rows = [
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
            apiClientProvider.overrideWithValue(api),
            connectivityProvider.overrideWith((ref) => Stream.value(true)),
            technicianNotificationsProvider.overrideWith((ref) async => rows),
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
      rows = [
        {...rows[0], 'readAt': '2026-12-07T10:00:00Z'},
        rows[1],
      ];
      await tester.tap(find.byKey(const Key('inbox-mark-read-n1')));
      await tester.pumpAndSettle();
      expect(api.postedPaths, ['/api/v1/technician/notifications/n1/read']);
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
    final gate = Completer<List<Map<String, dynamic>>>();
    var fail = true;

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          technicianNotificationsProvider.overrideWith((ref) {
            if (fail) return gate.future;
            return Future.value(const <Map<String, dynamic>>[]);
          }),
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

    fail = false;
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
          technicianNotificationsProvider.overrideWith(
            (ref) async => [
              {
                'id': 'n1',
                'type': 'JOB_ASSIGNED',
                'readAt': null,
                'createdAt': '2026-12-03T05:00:00Z',
                'payloadJson': '{"reference":"AUD-1"}',
              },
            ],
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
}
