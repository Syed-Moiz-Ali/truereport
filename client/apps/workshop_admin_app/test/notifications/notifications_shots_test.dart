import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/notifications/notifications_page.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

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
  'jobsNotificationsEmpty': 'No notifications yet',
  'notificationsEmptyUnread': 'All caught up — no unread notifications',
  'commonLoadFailed': 'Could not load notifications',
  'retryAction': 'Retry',
  'notifJobCompleted': 'Inspection completed',
  'notifJobPublished': 'Report published',
  'notifJobAssigned': 'Technician assigned',
  'dashAgoMinutes': '{count}m ago',
  'dashAgoHours': '{count}h ago',
  'dashAgoDays': '{count}d ago',
};

const Map<String, String> _ar = <String, String>{
  'dashboardTab': 'نظرة عامة',
  'jobsTab': 'المهام',
  'staffTab': 'الموظفون',
  'templatesTab': 'القوالب',
  'settings': 'الإعدادات',
  'signOut': 'تسجيل الخروج',
  'navMain': 'التنقل الرئيسي',
  'jobsNotificationsTab': 'الإشعارات',
  'jobsNotificationsTitle': 'الإشعارات',
  'filterAll': 'الكل',
  'jobsNotificationsUnreadOnly': 'غير المقروءة',
  'refresh': 'تحديث',
  'jobsNotificationsMarkRead': 'تحديد كمقروء',
  'jobsNotificationsMarkedRead': 'تم التحديد كمقروء',
  'jobsNotificationsEmpty': 'لا توجد إشعارات بعد',
  'notificationsEmptyUnread':
      'أنت مطلع على كل شيء — لا توجد إشعارات غير مقروءة',
  'commonLoadFailed': 'تعذر تحميل الإشعارات',
  'retryAction': 'إعادة المحاولة',
  'notifJobCompleted': 'اكتمل الفحص',
  'notifJobPublished': 'تم نشر التقرير',
  'notifJobAssigned': 'تم تعيين فني',
  'dashAgoMinutes': 'منذ {count} د',
  'dashAgoHours': 'منذ {count} س',
  'dashAgoDays': 'منذ {count} ي',
};

/// Fixture timestamps are computed relative to now with a +2h safety
/// margin past the day boundary, so the rendered "{count}d ago"
/// buckets (4d) are identical on any run date. Literal ISO fixtures
/// here drifted daily (RELEASE.1 root cause).
String _isoAgo(Duration ago) =>
    DateTime.now().toUtc().subtract(ago).toIso8601String();

final _items = <WorkshopNotification>[
  WorkshopNotification(
    id: 'n1',
    type: 'JOB_COMPLETED',
    payloadJson:
        '{"jobId":"j1","reference":"TR-1001","reason":"Ready for review"}',
    readAt: null,
    createdAt: _isoAgo(const Duration(days: 4, hours: 2)),
  ),
  WorkshopNotification(
    id: 'n2',
    type: 'JOB_ASSIGNED',
    payloadJson: '{"jobId":"j2","reference":"TR-1002"}',
    readAt: null,
    createdAt: _isoAgo(const Duration(days: 4, hours: 3)),
  ),
  WorkshopNotification(
    id: 'n3',
    type: 'JOB_PUBLISHED',
    payloadJson: '{"jobId":"j3","reference":"TR-1003"}',
    readAt: _isoAgo(const Duration(days: 4, hours: 4)),
    createdAt: _isoAgo(const Duration(days: 4, hours: 5)),
  ),
];

Widget _shell(Widget child) =>
    WorkshopAdminShell(location: '/workshop/notifications', child: child);

void main() {
  final defaultOverrides = workshopOverrides(
    notificationsAllOverride: notificationsProvider(false)
        .overrideWith((ref) async => _items),
    notificationsUnreadOverride: notificationsProvider(true).overrideWith(
      (ref) async => _items.where((e) => !e.isRead).toList(growable: false),
    ),
  );

  testWidgets('notifications_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: defaultOverrides,
      messages: _en,
      child: _shell(const NotificationsPage()),
    );
    await expectShot(tester, 'goldens/notifications_390.png');
  });

  testWidgets('notifications_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: defaultOverrides,
      messages: _ar,
      child: _shell(const NotificationsPage()),
    );
    await expectShot(tester, 'goldens/notifications_390_rtl.png');
  });

  testWidgets('notifications_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: defaultOverrides,
      messages: _en,
      child: _shell(const NotificationsPage()),
    );
    await expectShot(tester, 'goldens/notifications_390_200.png');
  });

  testWidgets('notifications_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: defaultOverrides,
      messages: _en,
      child: _shell(const NotificationsPage()),
    );
    await expectShot(tester, 'goldens/notifications_768.png');
  });

  testWidgets('notifications_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: defaultOverrides,
      messages: _en,
      child: _shell(const NotificationsPage()),
    );
    await expectShot(tester, 'goldens/notifications_1440.png');
  });

  testWidgets('notifications_loading', (tester) async {
    final completer = Completer<List<WorkshopNotification>>();
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: workshopOverrides(
          notificationsAllOverride: notificationsProvider(false)
              .overrideWith((ref) => completer.future),
        ),
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_en),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: wsTheme(),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            home: _shell(const NotificationsPage()),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 80));
    await expectShot(tester, 'goldens/notifications_loading.png');
  });

  testWidgets('notifications_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      overrides: workshopOverrides(),
      messages: _en,
      child: _shell(const NotificationsPage()),
    );
    await expectShot(tester, 'goldens/notifications_empty.png');
  });

  testWidgets('notifications_unread_only', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      overrides: defaultOverrides,
      messages: _en,
      child: _shell(const NotificationsPage()),
    );
    await tester.tap(find.text('Unread'));
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/notifications_unread_only.png');
  });

  testWidgets('notifications_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      overrides: workshopOverrides(
        notificationsAllOverride: notificationsProvider(false).overrideWith(
          (ref) => Future<List<WorkshopNotification>>.error(
            StateError('load failed'),
          ),
        ),
      ),
      messages: _en,
      child: _shell(const NotificationsPage()),
    );
    await expectShot(tester, 'goldens/notifications_error.png');
  });

  testWidgets('notifications_job_tap', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      overrides: defaultOverrides,
      messages: _en,
      child: _shell(const NotificationsPage()),
    );
    await expectShot(tester, 'goldens/notifications_job_tap.png');
  });
}
