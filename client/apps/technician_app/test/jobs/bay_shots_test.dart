/// Real-font golden screenshots of the Torque bay board (T2): 390, RTL,
/// 200%, 768, 1024, loading, empty, error, offline, filter sheet.
library;

import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/jobs/bay_home_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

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
  'technicianBayToStart': '{count} to start',
  'technicianBayInProgress': '{count} in progress',
  'technicianBayDone': '{count} done',
  'technicianBayNoCar': 'No car in the bay',
  'technicianBayAllCaughtUp': 'All caught up',
  'technicianBayFilterTitle': 'Filter',
  'technicianBayFilterDay': 'When',
  'technicianBayFilterStatus': 'Status',
  'technicianBayApply': 'Apply',
  'technicianBayClear': 'Clear',
  'technicianBaySearchHint': 'Plate, customer, job or VIN',
  'technicianBaySearchLoaded': 'Search covers the jobs loaded on this phone.',
  'technicianBayNoResults': 'No cars match this filter',
  'technicianBayItemsOf': '{done} of {total}',
  'technicianBayDoneRow': 'Done today · {count}',
  'technicianBayToStartLabel': 'To start',
  'technicianBayInProgressLabel': 'In progress',
  'technicianBayDoneLabel': 'Done',
  'technicianBayLive': 'LIVE',
  'technicianBayNext': 'NEXT',
  'technicianBayJobsCountMany': '{count} jobs',
  'technicianBayJobsCountOne': '1 job',
  'technicianBayKpiJobs': 'Jobs',
  'technicianBayKpiDone': 'Done',
  'technicianBayKpiLeft': 'Left',
  'technicianBayKpiOverdue': 'Overdue',
  'technicianBayMore': '+{count} more',
  'technicianBayStartedAt': 'Started {time}',
  'jobsOpenJob': 'Open job',
  'technicianBayEmptyBody':
      'New jobs appear here when the workshop assigns them.',
  'technicianQueueSectionToday': 'Today',
  'technicianQueueSectionUpcoming': 'Upcoming',
  'technicianQueueSectionUnfinished': 'Unfinished',
  'technicianQueueSectionNow': 'Now',
  'technicianDeckContinueAction': 'Continue inspection',
  'start': 'Start inspection',
  'jobsNotificationsTitle': 'Notifications',
  'offlineBanner': 'Offline. Changes are saved on this phone.',
  'refresh': 'Refresh',
  'jobsCreateCta': 'Create job',
  'newJob': 'New job',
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
  'technicianBayToStart': '{count} للبدء',
  'technicianBayInProgress': '{count} قيد التنفيذ',
  'technicianBayDone': '{count} مكتملة',
  'technicianBayNoCar': 'لا توجد سيارة في الحظيرة',
  'technicianBayAllCaughtUp': 'كل شيء منجز',
  'technicianBayFilterTitle': 'تصفية',
  'technicianBayFilterDay': 'متى',
  'technicianBayFilterStatus': 'الحالة',
  'technicianBayApply': 'تطبيق',
  'technicianBayClear': 'مسح',
  'technicianBaySearchHint': 'رقم اللوحة أو العميل أو المهمة',
  'technicianBaySearchLoaded': 'البحث يشمل المهام المحملة على هذا الهاتف.',
  'technicianBayNoResults': 'لا توجد سيارات مطابقة لهذا الفلتر',
  'technicianBayItemsOf': '{done} من {total}',
  'technicianBayDoneRow': 'مكتمل اليوم · {count}',
  'technicianBayToStartLabel': 'للبدء',
  'technicianBayInProgressLabel': 'قيد التنفيذ',
  'technicianBayDoneLabel': 'مكتمل',
  'technicianBayLive': 'مباشر',
  'technicianBayNext': 'التالي',
  'technicianBayJobsCountMany': '{count} مهام',
  'technicianBayJobsCountOne': 'مهمة واحدة',
  'technicianBayKpiJobs': 'مهام',
  'technicianBayKpiDone': 'مكتملة',
  'technicianBayKpiLeft': 'متبقية',
  'technicianBayKpiOverdue': 'متأخرة',
  'technicianBayMore': '+{count} أخرى',
  'technicianBayStartedAt': 'بدأ {time}',
  'jobsOpenJob': 'فتح المهمة',
  'technicianBayEmptyBody': 'تظهر المهام الجديدة هنا عند تعيينها من الورشة.',
  'technicianQueueSectionToday': 'اليوم',
  'technicianQueueSectionUpcoming': 'قادم',
  'technicianQueueSectionUnfinished': 'غير منتهية',
  'technicianQueueSectionNow': 'الآن',
  'technicianDeckContinueAction': 'متابعة الفحص',
  'start': 'بدء الفحص',
  'jobsNotificationsTitle': 'الإشعارات',
  'offlineBanner': 'غير متصل. التغييرات محفوظة على هذا الهاتف.',
  'refresh': 'تحديث',
  'jobsCreateCta': 'إنشاء وظيفة',
  'newJob': 'وظيفة جديدة',
  'retryAction': 'إعادة المحاولة',
  'error': 'خطأ',
  'genericError': 'حدث خطأ ما.',
  'search': 'بحث',
  'filterAll': 'الكل',
  'technicianNoJobsBody': 'لا توجد مهام مطابقة للفلاتر.',
  'statusAssigned': 'معينة',
  'statusInProgress': 'قيد التنفيذ',
  'statusPendingReview': 'بانتظار المراجعة',
  'statusCompleted': 'مكتملة',
};

List<JobSummary> _sampleJobs() => [
  fixtures.jobSummary(
    id: 'job-live',
    reference: 'JOB-10485',
    status: 'IN_PROGRESS',
    vehicleMake: 'Toyota',
    vehicleModel: 'Land Cruiser',
    vehicleYear: 2023,
    vehiclePlate: 'AUD-354626',
    customerName: 'Ahmed Al Mansoori',
    scheduledAt: '2026-12-01T09:00:00+04:00',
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
    scheduledAt: '2026-12-01T15:30:00+04:00',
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
    scheduledAt: '2026-12-01T17:00:00+04:00',
    completedItems: 0,
    totalItems: 30,
  ),
  fixtures.jobSummary(
    id: 'job-done',
    reference: 'JOB-10480',
    // M2-02/X-G2: COMPLETED is not a server job status; use PENDING_REVIEW.
    status: 'PENDING_REVIEW',
    vehicleMake: 'Toyota',
    vehicleModel: 'Camry',
    vehicleYear: 2022,
    vehiclePlate: 'DXB-11022',
    scheduledAt: '2026-12-01T08:00:00+04:00',
    completedItems: 30,
    totalItems: 30,
  ),
];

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
    selectable: false,
    order: 3,
  ),
];

enum _BayShotState { jobs, loading, empty, error, offline }

Future<void> _shot(
  WidgetTester tester, {
  required String name,
  required double width,
  required double height,
  bool rtl = false,
  double scale = 1,
  _BayShotState state = _BayShotState.jobs,
  bool openFilter = false,
  bool openDone = false,
}) async {
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final store = OfflineStore(
    OfflineDatabase(NativeDatabase.memory()),
    strictScope: false,
  );
  addTearDown(store.close);
  final gate = Completer<JobSummaryPage>();

  Future<JobSummaryPage> Function(TechnicianJobsQuery) onPage;
  switch (state) {
    case _BayShotState.loading:
      onPage = (q) => gate.future;
    case _BayShotState.empty:
      onPage = (q) async => const JobSummaryPage(
        items: [],
        page: 0,
        size: 20,
        total: 0,
        totalPages: 1,
      );
    case _BayShotState.error:
      onPage = (q) => Future<JobSummaryPage>.error(Exception('boom'));
    case _BayShotState.jobs || _BayShotState.offline:
      final jobs = _sampleJobs();
      onPage = (q) async => JobSummaryPage(
        items: jobs,
        page: 0,
        size: q.size,
        total: jobs.length,
        totalPages: 1,
      );
  }

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianJobPageProvider.overrideWith((ref, q) => onPage(q)),
        statusesProvider('job').overrideWith((ref) async => _statuses()),
        connectivityProvider.overrideWith(
          (ref) => Stream.value(state != _BayShotState.offline),
        ),
        syncQueueStatusProvider.overrideWith(
          (ref) async =>
              const SyncQueueStatus(pending: 0, failed: 0, conflicts: 0),
        ),
        pendingOperationsProvider.overrideWith((ref) async => const []),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(rtl ? _arStrings : _enStrings),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
          locale: Locale(rtl ? 'ar' : 'en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(body: TechnicianBayPage(now: _pinnedNow)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
  if (state != _BayShotState.loading) {
    await tester.pumpAndSettle();
  }

  if (openFilter) {
    await tester.tap(find.byKey(const Key('bay-filter-button')));
    await tester.pumpAndSettle();
  }
  if (openDone) {
    await tester.ensureVisible(find.text('Done today · 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done today · 1'));
    await tester.pumpAndSettle();
  }

  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('screenshots/$name.png'),
  );
}

/// L2-03 bundled-ARB variant: real generated Arabic strings through the
/// production `uiStringsProvider` + bundled locale seed (the hand-map
/// [_shot] above stays the baseline and its goldens are untouched).
Future<void> _bundledShot(WidgetTester tester, {required String name}) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final store = OfflineStore(
    OfflineDatabase(NativeDatabase.memory()),
    strictScope: false,
  );
  addTearDown(store.close);
  final jobs = _sampleJobs();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianJobPageProvider.overrideWith(
          (ref, q) async => JobSummaryPage(
            items: jobs,
            page: 0,
            size: q.size,
            total: jobs.length,
            totalPages: 1,
          ),
        ),
        statusesProvider('job').overrideWith((ref) async => _statuses()),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
        syncQueueStatusProvider.overrideWith(
          (ref) async =>
              const SyncQueueStatus(pending: 0, failed: 0, conflicts: 0),
        ),
        pendingOperationsProvider.overrideWith((ref) async => const []),
        bundledLocaleProvider(technicianUiMessageClient).overrideWith(
          () => BundledLocaleController(
            technicianUiMessageClient,
            initialCode: 'ar',
          ),
        ),
      ],
      child: Consumer(
        builder: (context, ref, _) => UiStringsScope(
          strings: ref.watch(uiStringsProvider),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTorqueTheme(AppTheme.light),
            locale: const Locale('ar'),
            supportedLocales: bundledSupportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              CommonLocalizations.delegate,
              TechnicianLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(body: TechnicianBayPage(now: _pinnedNow)),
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
  testWidgets('bay_390', (tester) async {
    await _shot(tester, name: 'bay_390', width: 390, height: 844);
  });

  testWidgets('bay_390_rtl', (tester) async {
    await _shot(
      tester,
      name: 'bay_390_rtl',
      width: 390,
      height: 844,
      rtl: true,
    );
  });

  testWidgets('bay_390_200', (tester) async {
    await _shot(
      tester,
      name: 'bay_390_200',
      width: 390,
      height: 844,
      scale: 2.0,
    );
  });

  testWidgets('bay_768', (tester) async {
    await _shot(tester, name: 'bay_768', width: 768, height: 1024);
  });

  testWidgets('bay_1024', (tester) async {
    await _shot(tester, name: 'bay_1024', width: 1024, height: 768);
  });

  testWidgets('bay_loading', (tester) async {
    await _shot(
      tester,
      name: 'bay_loading',
      width: 390,
      height: 844,
      state: _BayShotState.loading,
    );
  });

  testWidgets('bay_empty', (tester) async {
    await _shot(
      tester,
      name: 'bay_empty',
      width: 390,
      height: 844,
      state: _BayShotState.empty,
    );
  });

  testWidgets('bay_error', (tester) async {
    await _shot(
      tester,
      name: 'bay_error',
      width: 390,
      height: 844,
      state: _BayShotState.error,
    );
  });

  testWidgets('bay_offline', (tester) async {
    await _shot(
      tester,
      name: 'bay_offline',
      width: 390,
      height: 844,
      state: _BayShotState.offline,
    );
  });

  testWidgets('bay_done_expanded', (tester) async {
    await _shot(
      tester,
      name: 'bay_done_expanded',
      width: 390,
      height: 844,
      openDone: true,
    );
  });

  testWidgets('bay_filter_sheet', (tester) async {
    await _shot(
      tester,
      name: 'bay_filter_sheet',
      width: 390,
      height: 844,
      openFilter: true,
    );
  });

  testWidgets('bay_390_ar', (tester) async {
    await _bundledShot(tester, name: 'bay_390_ar');
  });
}
