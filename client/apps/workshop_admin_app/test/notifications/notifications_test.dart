import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/notifications/notifications_page.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';

const Map<String, String> _en = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'jobsNotificationsTitle': 'Notifications',
  'filterAll': 'All',
  'jobsNotificationsUnreadOnly': 'Unread',
  'refresh': 'Refresh',
  'jobsNotificationsMarkRead': 'Mark read',
  'jobsNotificationsMarkedRead': 'Marked as read',
  'jobsNotificationsEmpty': 'No notifications',
  'notificationsEmptyUnread': 'All caught up — no unread notifications',
  'commonLoadFailed': 'Could not load',
  'retryAction': 'Retry',
  'notifJobCompleted': 'Inspection completed',
  'notifJobPublished': 'Report published',
  'notifJobVehiclePhoto': 'Vehicle photo updated',
  'dashAgoMinutes': '{count}m ago',
  'dashAgoHours': '{count}h ago',
  'dashAgoDays': '{count}d ago',
};

class _FakeNotificationsApi implements AdminApi {
  final List<String> markedIds = <String>[];

  @override
  Future<WorkshopNotification> readNotification(String id) async {
    markedIds.add(id);
    return WorkshopNotification(
      id: id,
      type: 'JOB_COMPLETED',
      payloadJson: null,
      readAt: '2026-12-08T12:00:00Z',
      createdAt: '2026-12-08T10:00:00Z',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

void main() {
  test('ParsedNotificationPayload & notificationTitleFor safely decode and map', () {
    final parsed = ParsedNotificationPayload.parse(
      '{"jobId":"job-1","reference":"TR-1001","reason":"Brake check"}',
    );
    expect(parsed.jobId, 'job-1');
    expect(parsed.reference, 'TR-1001');
    expect(parsed.reason, 'Brake check');

    final bad = ParsedNotificationPayload.parse('{not valid json');
    expect(bad.jobId, isNull);
    expect(bad.reference, isNull);

    final t = UiStrings.fromMessages(_en);
    expect(notificationTitleFor(t, 'JOB_COMPLETED'), 'Inspection completed');
    expect(
      notificationTitleFor(t, 'JOB_VEHICLE_PHOTO_UPLOADED'),
      'Vehicle photo updated',
    );
    expect(notificationTitleFor(t, 'CUSTOM_EVENT_TYPE'), 'Custom Event Type');
  });

  testWidgets(
    'notifications list filters, mark read, empty-unread, and error retry',
    (tester) async {
      final api = _FakeNotificationsApi();
      final all = <WorkshopNotification>[
        const WorkshopNotification(
          id: 'n1',
          type: 'JOB_COMPLETED',
          payloadJson: '{"jobId":"j1","reference":"TR-1001","reason":"Ready"}',
          readAt: null,
          createdAt: '2026-12-08T10:00:00Z',
        ),
        const WorkshopNotification(
          id: 'n2',
          type: 'JOB_PUBLISHED',
          payloadJson: '{"jobId":"j2","reference":"TR-1002"}',
          readAt: '2026-12-08T11:00:00Z',
          createdAt: '2026-12-08T09:00:00Z',
        ),
        const WorkshopNotification(
          id: 'n3',
          type: 'JOB_CREATED_BY_TECHNICIAN',
          payloadJson: '{"jobId":"j3","reference":"TR-1003"}',
          readAt: null,
          createdAt: '2026-12-08T08:00:00Z',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: workshopOverrides(
            notificationsAllOverride:
                notificationsProvider(false).overrideWith((ref) async => all),
            notificationsUnreadOverride: notificationsProvider(true).overrideWith(
              (ref) async => const <WorkshopNotification>[],
            ),
          ),
          child: ProviderScope(
            overrides: [adminApiProvider.overrideWithValue(api)],
            child: UiStringsScope(
              strings: UiStrings.fromMessages(_en),
              child: MaterialApp(
                theme: wsTheme(),
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                ],
                home: const Scaffold(body: NotificationsPage()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Humanized titles and details; never raw JSON or JOB_COMPLETED.
      expect(find.text('Inspection completed'), findsOneWidget);
      expect(find.text('Report published'), findsOneWidget);
      // JC-07 type has no catalog key yet: the inbox humanizes it generically.
      expect(find.text('Job Created By Technician'), findsOneWidget);
      expect(find.textContaining('JOB_COMPLETED'), findsNothing);
      expect(find.textContaining('{"jobId"'), findsNothing);

      // Mark read on n1.
      await tester.tap(find.byKey(const Key('notification-mark-read-n1')));
      await tester.pumpAndSettle();
      expect(api.markedIds, ['n1']);

      // Switch to Unread -> shows empty-unread state.
      await tester.tap(find.text('Unread'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('notifications-empty-unread')),
        findsOneWidget,
      );
    },
  );

  testWidgets('tap notification marks read and routes to /workshop/jobs/:id', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final api = _FakeNotificationsApi();
    final unreadList = <WorkshopNotification>[
      const WorkshopNotification(
        id: 'n1',
        type: 'JOB_COMPLETED',
        payloadJson: '{"jobId":"j-42","reference":"TR-1042"}',
        readAt: null,
        createdAt: '2026-12-08T10:00:00Z',
      ),
    ];

    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: workshopOverrides(
          notificationsAllOverride: notificationsProvider(false).overrideWith(
            (ref) async => unreadList,
          ),
        ),
        child: ProviderScope(
          overrides: [adminApiProvider.overrideWithValue(api)],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              final router = ref.watch(adminRouterProvider);
              return UiStringsScope(
                strings: UiStrings.fromMessages(_en),
                child: MaterialApp.router(
                  routerConfig: router,
                  theme: wsTheme(),
                  localizationsDelegates: const [
                    GlobalMaterialLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final router = container.read(adminRouterProvider);
    router.go('/workshop/notifications');
    await tester.pumpAndSettle();

    // Shell bell badge is visible because unreadList has 1 unread item.
    expect(
      find.byKey(const Key('workshop-notifications-badge')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('notification-n1')));
    await tester.pumpAndSettle();

    expect(api.markedIds, ['n1']);
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/j-42',
    );
  });

  testWidgets('shell bell hides badge when all notifications are read', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: workshopOverrides(
          notificationsAllOverride: notificationsProvider(false).overrideWith(
            (ref) async => const <WorkshopNotification>[
              WorkshopNotification(
                id: 'n2',
                type: 'JOB_PUBLISHED',
                payloadJson: '{"jobId":"j2"}',
                readAt: '2026-12-08T11:00:00Z',
                createdAt: '2026-12-08T09:00:00Z',
              ),
            ],
          ),
        ),
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_en),
          child: MaterialApp(
            theme: wsTheme(),
            home: const WorkshopAdminShell(
              location: '/workshop/overview',
              child: SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('workshop-notifications-badge')), findsNothing);
  });

  testWidgets('notifications error state triggers retry', (tester) async {
    var fail = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: workshopOverrides(
          notificationsAllOverride: notificationsProvider(false).overrideWith(
            (ref) async {
              if (fail) throw StateError('boom');
              return const <WorkshopNotification>[];
            },
          ),
        ),
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_en),
          child: MaterialApp(
            theme: wsTheme(),
            home: const Scaffold(body: NotificationsPage()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notifications-error')), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notifications-empty')), findsOneWidget);
  });

  testWidgets('notifications loading skeleton renders while future is pending', (
    tester,
  ) async {
    final completer = Completer<List<WorkshopNotification>>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: workshopOverrides(
          notificationsAllOverride: notificationsProvider(false).overrideWith(
            (ref) => completer.future,
          ),
        ),
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_en),
          child: MaterialApp(
            theme: wsTheme(),
            home: const Scaffold(body: NotificationsPage()),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('notifications-loading')), findsOneWidget);
  });
}
