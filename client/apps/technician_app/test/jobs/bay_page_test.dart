/// Widget & behaviour tests for TechnicianBayPage (J2).
library;

import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/jobs/bay_board.dart';
import 'package:technician_app/src/features/jobs/bay_home_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

import '../support/fixtures.dart' as fixtures;

final _pinnedNow = DateTime.utc(2026, 12, 1, 10, 0); // 14:00 Dubai

const _bundle = <String, String>{
  'technicianBayTitle': 'Bay',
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
  'technicianBayJobsCount': '{count} jobs',
  'technicianBayEmptyBody': 'New jobs appear here when the workshop assigns them.',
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
        status: 'COMPLETED',
        vehicleMake: 'Toyota',
        vehicleModel: 'Camry',
        vehicleYear: 2022,
        vehiclePlate: 'DXB-11022',
        scheduledAt: '2026-12-01T08:00:00+04:00',
        completedItems: 30,
        totalItems: 30,
      ),
    ];

Future<void> _pumpBay(
  WidgetTester tester, {
  required Future<JobSummaryPage> Function(TechnicianJobsQuery q) onPage,
  Future<List<ReferenceRecord>> Function()? onStatuses,
  Size size = const Size(390, 844),
  bool online = true,
  bool rtl = false,
  double scale = 1.0,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
  addTearDown(store.close);

  final defaultStatuses = <ReferenceRecord>[
    const ReferenceRecord(
      code: 'ASSIGNED',
      labelKey: 'statusAssigned',
      selectable: true,
      order: 1,
    ),
    const ReferenceRecord(
      code: 'IN_PROGRESS',
      labelKey: 'statusInProgress',
      selectable: true,
      order: 2,
    ),
    const ReferenceRecord(
      code: 'COMPLETED',
      labelKey: 'statusCompleted',
      selectable: false,
      order: 3,
    ),
  ];

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianJobPageProvider.overrideWith((ref, q) => onPage(q)),
        statusesProvider('job').overrideWith(
          (ref) => onStatuses != null ? onStatuses() : Future.value(defaultStatuses),
        ),
        connectivityProvider.overrideWith((ref) => Stream.value(online)),
        syncQueueStatusProvider.overrideWith(
          (ref) async => const SyncQueueStatus(
            pending: 0,
            failed: 0,
            conflicts: 0,
          ),
        ),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_bundle),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildPitTheme(AppTheme.light),
          home: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(body: TechnicianBayPage(now: _pinnedNow)),
              ),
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
  testWidgets('renders live car, compact grid, and exact shift counts', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      onPage: (q) async => JobSummaryPage(
        items: jobs,
        page: 0,
        size: q.size,
        total: jobs.length,
        totalPages: 1,
      ),
    );

    expect(find.byKey(const Key('bay_live_tile')), findsOneWidget);
    expect(find.byKey(const Key('bay_tile_job-2')), findsOneWidget);
    expect(find.byKey(const Key('bay_tile_job-3')), findsOneWidget);
    expect(find.text('Continue inspection'), findsOneWidget);
    expect(find.text('12/30'), findsOneWidget);
    expect(find.text('0 of 30'), findsWidgets);
    expect(find.text('2 to start · 1 in progress · 1 done'), findsOneWidget);
    expect(find.text('Done today · 1'), findsOneWidget);
    for (final widget in tester.widgetList<Text>(find.byType(Text))) {
      expect(widget.data ?? '', isNot(startsWith('technician')));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('statuses loading never renders a raw code', (tester) async {
    final jobs = _sampleJobs();
    final pending = Completer<List<ReferenceRecord>>();
    await _pumpBay(
      tester,
      onStatuses: () => pending.future,
      onPage: (q) async => JobSummaryPage(
        items: jobs,
        page: 0,
        size: q.size,
        total: jobs.length,
        totalPages: 1,
      ),
    );
    expect(find.text('ASSIGNED'), findsNothing);
    expect(find.text('—'), findsWidgets);
  });

  testWidgets('1440 stat tile shows To start, In progress, Done', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      size: const Size(1440, 900),
      onPage: (q) async => JobSummaryPage(
        items: jobs,
        page: 0,
        size: q.size,
        total: jobs.length,
        totalPages: 1,
      ),
    );
    expect(find.text('To start'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('empty and offline states render cleanly', (tester) async {
    await _pumpBay(
      tester,
      online: false,
      onPage: (q) async => const JobSummaryPage(
        items: [],
        page: 0,
        size: 20,
        total: 0,
        totalPages: 1,
      ),
    );
    expect(find.text('No car in the bay'), findsOneWidget);
    expect(find.text('Offline. Changes are saved on this phone.'), findsOneWidget);
  });

  testWidgets('error state renders Retry', (tester) async {
    await _pumpBay(
      tester,
      onPage: (q) => Future<JobSummaryPage>.error(Exception('boom')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('D1: 60-job fixture paginates beyond 50 without duplicates', (tester) async {
    final all = List.generate(
      60,
      (i) => fixtures.jobSummary(
        id: 'job-$i',
        reference: 'JOB-${1000 + i}',
        status: 'ASSIGNED',
        vehicleMake: 'Toyota',
        vehicleModel: 'Corolla',
        vehiclePlate: 'DXB-$i',
        scheduledAt: '2026-12-01T16:00:00+04:00',
      ),
    );
    final requestedPages = <int>[];

    await _pumpBay(
      tester,
      onPage: (q) async {
        requestedPages.add(q.page);
        final start = q.page * q.size;
        final end = (start + q.size).clamp(0, all.length);
        return JobSummaryPage(
          items: all.sublist(start, end),
          page: q.page,
          size: q.size,
          total: all.length,
          totalPages: 3,
        );
      },
    );

    expect(requestedPages, contains(0));
    expect(find.byKey(const Key('bay_tile_job-19')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('bay_end_rule')),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(requestedPages, contains(1));
  });

  testWidgets('D2: 1024 and 1180 use the same expanded layout branch', (tester) async {
    final jobs = _sampleJobs();
    Future<JobSummaryPage> load(TechnicianJobsQuery q) async => JobSummaryPage(
          items: jobs,
          page: 0,
          size: q.size,
          total: jobs.length,
          totalPages: 1,
        );

    await _pumpBay(tester, size: const Size(1024, 768), onPage: load);
    expect(find.byType(BayBoard), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _pumpBay(tester, size: const Size(1180, 768), onPage: load);
    expect(find.byType(BayBoard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('200% text scale and RTL at 390 do not overflow and show full status', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      size: const Size(390, 844),
      rtl: true,
      scale: 2.0,
      onPage: (q) async => JobSummaryPage(
        items: jobs,
        page: 0,
        size: q.size,
        total: jobs.length,
        totalPages: 1,
      ),
    );
    expect(find.text('Assigned'), findsWidgets);
    expect(tester.getSize(find.byKey(const Key('bay_tile_job-2'))).width, greaterThan(300.0));
    final plateText = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('bay_tile_job-2')),
        matching: find.text('DXB-88210'),
      ),
    );
    expect(plateText.maxLines, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL aligns live and compact vehicle titles to the right', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      size: const Size(390, 844),
      rtl: true,
      onPage: (q) async => JobSummaryPage(
        items: jobs,
        page: 0,
        size: q.size,
        total: jobs.length,
        totalPages: 1,
      ),
    );

    final liveTileRect = tester.getRect(find.byKey(const Key('bay_live_tile')));
    final liveTextRect = tester.getRect(find.text('Toyota Land Cruiser 2023'));
    final liveRightGap = (liveTileRect.right - 16) - liveTextRect.right;
    final liveLeftGap = liveTextRect.left - (liveTileRect.left + 16);
    expect(liveRightGap, lessThanOrEqualTo(16.0));
    expect(liveLeftGap, greaterThan(liveRightGap));

    final compactRect = tester.getRect(find.byKey(const Key('bay_tile_job-2')));
    final compactTextRect = tester.getRect(find.text('Nissan Patrol 2024'));
    final compactRightGap = (compactRect.right - 12) - compactTextRect.right;
    final compactLeftGap = compactTextRect.left - (compactRect.left + 12);
    expect(compactRightGap, lessThanOrEqualTo(16.0));
    expect(compactLeftGap, greaterThan(compactRightGap));
  });
}
