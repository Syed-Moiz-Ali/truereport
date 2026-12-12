/// Real-font golden screenshots for the Torque notification inbox (T7).
library;

import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/profile/notification_inbox_page.dart';
import 'package:technician_app/src/technician_providers.dart';

const Map<String, String> _enBundle = <String, String>{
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
  'notification.JOB_ASSIGNED': 'Inspection assigned',
  'notification.JOB_REJECTED': 'Inspection changes requested',
  'notification.JOB_PUBLISHED': 'Report published',
  'commonBack': 'Back',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianInboxTitle': 'الوارد',
  'jobsNotificationsTab': 'الإشعارات',
  'technicianInboxUnread':
      '{count, plural, =1{1 غير مقروء} other{{count} غير مقروءة}}',
  'technicianInboxEmpty': 'اطّلعت على كل شيء',
  'technicianInboxMarkRead': 'تحديد كمقروء',
  'technicianMarkAllReadConfirm':
      'وضع علامة مقروء على كل الإشعارات غير المقروءة؟',
  'technicianInboxOffline': 'عرض الإشعارات المحفوظة. اتصل بالإنترنت للتحديث.',
  'technicianInboxFallbackTitle': 'إشعار',
  'technicianInboxTodayAt': 'اليوم، {time}',
  'technicianInboxHoursAgo': 'منذ {count} س',
  'technicianInboxMinutesAgo': 'منذ {count} د',
  'technicianInboxJustNow': 'الآن',
  'technicianInboxLoadMore': 'تحميل المزيد',
  'notification.JOB_ASSIGNED': 'تم تعيين فحص',
  'notification.JOB_REJECTED': 'طُلبت تعديلات على الفحص',
  'notification.JOB_PUBLISHED': 'تم نشر التقرير',
  'commonBack': 'رجوع',
  'error': 'حدث خطأ',
  'genericError': 'حدث خطأ. حاول مرة أخرى.',
  'retryAction': 'إعادة المحاولة',
};

List<Map<String, dynamic>> _sampleRows({bool allRead = false}) => [
  {
    'id': 'n1',
    'type': 'JOB_REJECTED',
    'readAt': allRead ? '2026-12-03T06:00:00Z' : null,
    'createdAt': '2026-12-03T05:12:00Z',
    'payloadJson': '{"jobId":"job-1","reference":"AUD-354626","reason":"Confirm front brake pad measurement"}',
  },
  {
    'id': 'n2',
    'type': 'JOB_ASSIGNED',
    'readAt': allRead ? '2026-12-03T04:00:00Z' : null,
    'createdAt': '2026-12-03T04:05:00Z',
    'payloadJson': '{"jobId":"job-2","reference":"TOY-88210"}',
  },
  {
    'id': 'n3',
    'type': 'JOB_PUBLISHED',
    'readAt': '2026-12-02T11:30:00Z',
    'createdAt': '2026-12-02T11:20:00Z',
    'payloadJson': '{"reference":"NIS-40219"}',
  },
];

Future<void> _shot(
  WidgetTester tester, {
  required Size size,
  required String name,
  List<Map<String, dynamic>>? rows,
  bool fail = false,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);
  final list = rows ?? _sampleRows();
  final unread = list.where((r) => r['readAt'] == null).length;

  await tester.pumpWidget(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
        technicianInboxProvider.overrideWithBuild((ref, _) {
          if (fail) {
            return Future<NotificationInboxState>.error(Exception('network'));
          }
          return Future.value(
            NotificationInboxState(
              items: list,
              page: 0,
              size: 25,
              total: list.length,
              totalPages: 1,
              unread: unread,
            ),
          );
        }),
        enumsProvider('result')
            .overrideWith((ref) async => const <ReferenceRecord>[]),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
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
        home: const NotificationInboxPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
  });

  testWidgets('inbox_390', (tester) async {
    await _shot(tester, size: const Size(390, 844), name: 'inbox_390');
  });

  testWidgets('inbox_390_rtl', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'inbox_390_rtl',
      locale: const Locale('ar'),
    );
  });

  testWidgets('inbox_390_200', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'inbox_390_200',
      textScale: 2.0,
    );
  });

  testWidgets('inbox_empty', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'inbox_empty',
      rows: const [],
    );
  });

  testWidgets('inbox_error', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'inbox_error',
      fail: true,
    );
  });
}
