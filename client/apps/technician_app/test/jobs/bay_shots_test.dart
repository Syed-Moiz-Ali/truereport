/// Real-font golden screenshots of Bay Home (`/jobs`) and integrated Shell across sizes and states.
library;

import 'package:design_system/design_system.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/jobs/bay_home_page.dart';
import 'package:technician_app/src/features/shell/technician_shell.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

import '../support/fixtures.dart' as fixtures;

final _pinnedNow = DateTime.utc(2026, 12, 1, 10, 0); // 14:00 Dubai

const _enStrings = <String, String>{
  'technicianBayTitle': 'Bay',
  'technicianSyncTitle': 'Sync',
  'technicianProfileTitle': 'Profile',
  'technicianSyncPendingCount': '{count} waiting to sync',
  'technicianSyncConflictsCount': '{count} conflicts',
  'technicianSyncStateSyncing': 'Syncing',
  'technicianSyncOffline': 'Offline',
  'technicianBayLaterToday': 'Later today',
  'technicianBayDoneToday': 'Done today',
  'technicianBayScheduledCount': '{count} scheduled',
  'technicianBayJobsCount': '{count} jobs',
  'technicianBayToStart': '{count} to start',
  'technicianBayInProgress': '{count} in progress',
  'technicianBayDone': '{count} done',
  'technicianBayToStartLabel': 'To start',
  'technicianBayInProgressLabel': 'In progress',
  'technicianBayDoneLabel': 'Done',
  'technicianBayLive': 'LIVE',
  'technicianBayNext': 'NEXT',
  'technicianBayItemsOf': '{done} of {total}',
  'technicianBayDoneRow': 'Done today · {count}',
  'technicianBayNoCar': 'No car in the bay',
  'technicianBayAllCaughtUp': 'All caught up',
  'technicianBayEmptyBody':
      'New jobs appear here when the workshop assigns them.',
  'technicianBayFilterTitle': 'Filter',
  'technicianBayFilterDay': 'When',
  'technicianBayFilterStatus': 'Status',
  'technicianBayApply': 'Apply',
  'technicianBayClear': 'Clear',
  'technicianBaySearchHint': 'Plate, customer, job or VIN',
  'technicianBaySearchLoaded': 'Search covers the jobs loaded on this phone.',
  'technicianBayNoResults': 'No cars match this filter',
  'technicianQueueSectionToday': 'Today',
  'technicianQueueSectionUpcoming': 'Upcoming',
  'technicianQueueSectionUnfinished': 'Unfinished',
  'technicianQueueSectionNow': 'Now',
  'technicianDeckContinueAction': 'Continue inspection',
  'start': 'Start inspection',
  'jobsNotificationsTitle': 'Notifications',
  'offlineBanner': 'Offline. Changes are saved on this phone.',
  'refresh': 'Refresh',
  'retryAction': 'Retry',
  'error': 'Error',
  'genericError': 'Something went wrong.',
  'search': 'Search',
  'filterAll': 'All',
  'technicianNoJobsBody': 'No jobs match your filters.',
  'statusAssigned': 'Assigned',
  'statusInProgress': 'In progress',
  'statusPendingReview': 'Pending review',
  'statusCompleted': 'Completed',
};

const _arStrings = <String, String>{
  'technicianBayTitle': 'الحظيرة',
  'technicianSyncTitle': 'المزامنة',
  'technicianProfileTitle': 'الملف الشخصي',
  'technicianSyncPendingCount': '{count} في انتظار التزامن',
  'technicianSyncConflictsCount': '{count} تعارضات',
  'technicianSyncStateSyncing': 'التصفيق',
  'technicianSyncOffline': 'Offline',
  'technicianBayLaterToday': 'لاحقًا اليوم',
  'technicianBayDoneToday': 'مكتمل اليوم',
  'technicianBayScheduledCount': '{count} مجدولة',
  'technicianBayJobsCount': '{count} مهام',
  'technicianBayToStart': '{count} للبدء',
  'technicianBayInProgress': '{count} قيد التنفيذ',
  'technicianBayDone': '{count} مكتمل',
  'technicianBayToStartLabel': 'للبدء',
  'technicianBayInProgressLabel': 'قيد التنفيذ',
  'technicianBayDoneLabel': 'مكتمل',
  'technicianBayLive': 'مباشر',
  'technicianBayNext': 'التالي',
  'technicianBayItemsOf': '{done} من {total}',
  'technicianBayDoneRow': 'مكتمل اليوم · {count}',
  'technicianBayNoCar': 'لا توجد سيارة في الحظيرة',
  'technicianBayAllCaughtUp': 'كل شيء مكتمل',
  'technicianBayEmptyBody': 'تظهر المهام الجديدة هنا عندما تسندها الورشة.',
  'technicianBayFilterTitle': 'تصفية',
  'technicianBayFilterDay': 'متى',
  'technicianBayFilterStatus': 'الحالة',
  'technicianBayApply': 'تطبيق',
  'technicianBayClear': 'مسح',
  'technicianBaySearchHint': 'اللوحة أو العميل أو المهمة',
  'technicianBaySearchLoaded': 'يشمل البحث المهام المحمّلة على هذا الهاتف.',
  'technicianBayNoResults': 'لا توجد سيارات مطابقة',
  'technicianQueueSectionToday': 'اليوم',
  'technicianQueueSectionUpcoming': 'القادمة',
  'technicianQueueSectionUnfinished': 'غير مكتملة',
  'technicianQueueSectionNow': 'الآن',
  'technicianDeckContinueAction': 'متابعة الفحص',
  'start': 'بدء الفحص',
  'jobsNotificationsTitle': 'الإشعارات',
  'offlineBanner': 'غير متصل. يتم حفظ التغييرات على هذا الهاتف.',
  'refresh': 'تحديث',
  'retryAction': 'إعادة المحاولة',
  'error': 'خطأ',
  'genericError': 'حدث خطأ ما.',
  'search': 'بحث',
  'filterAll': 'الكل',
  'technicianNoJobsBody': 'لا توجد مهام مطابقة.',
  'statusAssigned': 'مُسند',
  'statusInProgress': 'قيد التنفيذ',
  'statusPendingReview': 'بانتظار المراجعة',
  'statusCompleted': 'مكتمل',
};

List<ReferenceRecord> _statuses() => const [
  ReferenceRecord(
    code: 'ASSIGNED',
    labelKey: 'statusAssigned',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'IN_PROGRESS',
    labelKey: 'statusInProgress',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'PENDING_REVIEW',
    labelKey: 'statusPendingReview',
    selectable: true,
    order: 3,
  ),
  ReferenceRecord(
    code: 'COMPLETED',
    labelKey: 'statusCompleted',
    selectable: false,
    order: 4,
  ),
];

List<JobSummary> _sampleJobs({DateTime? forDay}) {
  final d = forDay ?? _pinnedNow.add(const Duration(hours: 4));
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  final prefix = '$y-$m-$day';
  return [
    fixtures.jobSummary(
      id: 'job-live',
      reference: 'JOB-10485',
      status: 'IN_PROGRESS',
      vehicleMake: 'Toyota',
      vehicleModel: 'Land Cruiser',
      vehicleYear: 2023,
      vehiclePlate: 'AUD-354626',
      customerName: 'Ahmed Al Mansoori',
      scheduledAt: '${prefix}T09:00:00+04:00',
      completedItems: 12,
      totalItems: 30,
    ),
    fixtures.jobSummary(
      id: 'job-2',
      reference: 'JOB-10486',
      status: 'ASSIGNED',
      vehicleMake: 'Nissan',
      vehicleModel: 'Patrol',
      vehicleYear: 2024,
      vehiclePlate: 'DXB-88210',
      scheduledAt: '${prefix}T15:30:00+04:00',
      completedItems: 0,
      totalItems: 30,
    ),
    fixtures.jobSummary(
      id: 'job-3',
      reference: 'JOB-10487',
      status: 'ASSIGNED',
      vehicleMake: 'Lexus',
      vehicleModel: 'LX 600',
      vehicleYear: 2023,
      vehiclePlate: 'SHJ-44109',
      scheduledAt: '${prefix}T17:00:00+04:00',
      completedItems: 0,
      totalItems: 30,
    ),
    fixtures.jobSummary(
      id: 'job-4',
      reference: 'JOB-10488',
      status: 'ASSIGNED',
      vehicleMake: 'Toyota',
      vehicleModel: 'Corolla',
      vehicleYear: 2024,
      vehiclePlate: 'DXB-556210',
      scheduledAt: '${prefix}T18:30:00+04:00',
      completedItems: 0,
      totalItems: 30,
    ),
    fixtures.jobSummary(
      id: 'job-done',
      reference: 'JOB-10480',
      status: 'COMPLETED',
      vehicleMake: 'Toyota',
      vehicleModel: 'Camry',
      vehicleYear: 2022,
      vehiclePlate: 'DXB-11022',
      scheduledAt: '${prefix}T08:00:00+04:00',
      completedItems: 30,
      totalItems: 30,
    ),
  ];
}

Future<void> _shot(
  WidgetTester tester, {
  required String name,
  required double width,
  required double height,
  List<JobSummary>? jobs,
  bool online = true,
  bool rtl = false,
  double scale = 1.0,
  bool openFilter = false,
  bool scrollFilter = false,
  bool withShell = false,
  bool scrollToEnd = false,
  Key? scrollTargetKey,
  int syncPending = 0,
}) async {
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final list =
      jobs ??
      _sampleJobs(
        forDay: withShell ? _pinnedNow.add(const Duration(hours: 4)) : null,
      );
  final store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
  addTearDown(store.close);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianJobPageProvider.overrideWith(
          (ref, q) async => JobSummaryPage(
            items: list,
            page: 0,
            size: q.size,
            total: list.length,
            totalPages: 1,
          ),
        ),
        statusesProvider('job').overrideWith((ref) async => _statuses()),
        connectivityProvider.overrideWith((ref) => Stream.value(online)),
        syncQueueStatusProvider.overrideWith(
          (ref) async =>
              SyncQueueStatus(pending: syncPending, failed: 0, conflicts: 0),
        ),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(rtl ? _arStrings : _enStrings),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildPitTheme(AppTheme.light),
          locale: Locale(rtl ? 'ar' : 'en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, child) => Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          home: withShell
              ? TechnicianShell(index: 0, now: _pinnedNow)
              : Scaffold(body: TechnicianBayPage(now: _pinnedNow)),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));

  if (openFilter) {
    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    if (scrollFilter) {
      await tester.scrollUntilVisible(
        find.text('Pending review'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
    }
  }

  if (scrollToEnd || scrollTargetKey != null) {
    await tester.scrollUntilVisible(
      find.byKey(scrollTargetKey ?? const Key('bay_end_rule')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('screenshots/$name.png'),
  );
}

void main() {
  testWidgets('bay_390', (tester) async {
    await _shot(tester, name: 'bay_390', width: 390, height: 844);
    expect(find.text('Continue inspection'), findsOneWidget);
  });

  testWidgets('bay_390_empty', (tester) async {
    await _shot(
      tester,
      name: 'bay_390_empty',
      width: 390,
      height: 844,
      jobs: [],
    );
  });

  testWidgets('bay_390_offline', (tester) async {
    await _shot(
      tester,
      name: 'bay_390_offline',
      width: 390,
      height: 844,
      online: false,
    );
  });

  testWidgets('bay_390_rtl', (tester) async {
    await _shot(
      tester,
      name: 'bay_390_rtl',
      width: 390,
      height: 844,
      rtl: true,
    );
    expect(find.text('Assigned'), findsNothing);
  });

  testWidgets('bay_390_200', (tester) async {
    await _shot(
      tester,
      name: 'bay_390_200',
      width: 390,
      height: 844,
      scale: 2.0,
    );
    expect(find.text('Continue inspection'), findsOneWidget);
    expect(find.text('Assigned'), findsWidgets);
  });

  testWidgets('bay_390_200_scrolled', (tester) async {
    await _shot(
      tester,
      name: 'bay_390_200_scrolled',
      width: 390,
      height: 844,
      scale: 2.0,
      scrollTargetKey: const Key('bay_tile_job-2'),
    );
    expect(find.text('Assigned'), findsWidgets);
    expect(find.text('0 of 30'), findsWidgets);
  });

  testWidgets('bay_768', (tester) async {
    await _shot(tester, name: 'bay_768', width: 768, height: 1024);
  });

  testWidgets('bay_1024', (tester) async {
    await _shot(tester, name: 'bay_1024', width: 1024, height: 768);
  });

  testWidgets('bay_1180', (tester) async {
    await _shot(tester, name: 'bay_1180', width: 1180, height: 768);
  });

  testWidgets('bay_1440', (tester) async {
    await _shot(tester, name: 'bay_1440', width: 1440, height: 900);
  });

  testWidgets('bay_filter_sheet_390', (tester) async {
    await _shot(
      tester,
      name: 'bay_filter_sheet_390',
      width: 390,
      height: 844,
      openFilter: true,
    );
  });

  testWidgets('bay_filter_sheet_390_scrolled', (tester) async {
    await _shot(
      tester,
      name: 'bay_filter_sheet_390_scrolled',
      width: 390,
      height: 844,
      openFilter: true,
      scrollFilter: true,
    );
    expect(find.text('Pending review'), findsOneWidget);
  });

  testWidgets('bay_shell_390', (tester) async {
    await _shot(
      tester,
      name: 'bay_shell_390',
      width: 390,
      height: 844,
      withShell: true,
      syncPending: 3,
    );
    expect(find.byKey(const Key('shell-tab-bay')), findsOneWidget);
    expect(find.byKey(const Key('shell-sync-status')), findsOneWidget);
    expect(find.text('3 waiting to sync'), findsOneWidget);
  });

  testWidgets('bay_shell_390_scrolled', (tester) async {
    await _shot(
      tester,
      name: 'bay_shell_390_scrolled',
      width: 390,
      height: 844,
      withShell: true,
      scrollToEnd: true,
      syncPending: 3,
    );
    final dockTop = tester
        .getTopLeft(find.byKey(const Key('shell-tab-bay')))
        .dy;
    final doneBottom = tester.getBottomLeft(find.text('Done today · 1')).dy;
    expect(doneBottom, lessThanOrEqualTo(dockTop));
  });

  testWidgets('bay_shell_1440', (tester) async {
    await _shot(
      tester,
      name: 'bay_shell_1440',
      width: 1440,
      height: 900,
      withShell: true,
      syncPending: 3,
    );
    expect(find.byKey(const Key('shell-tab-bay')), findsOneWidget);
  });

  testWidgets('bay_shell_390_rtl', (tester) async {
    await _shot(
      tester,
      name: 'bay_shell_390_rtl',
      width: 390,
      height: 844,
      withShell: true,
      rtl: true,
      syncPending: 3,
    );
    expect(find.text('Assigned'), findsNothing);
  });
}
