/// Behaviour tests for TechnicianBayPage (Torque rebuild, T2): real page
/// driven by fake providers — live card, shift counts, grid/done rows,
/// filters, pagination, empty/error/loading/offline states, targets, RTL.
library;

import 'dart:async';

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/jobs/bay_home_page.dart';
import 'package:technician_app/src/features/jobs/bay_job_tile.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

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
    // M2-02/X-G2: COMPLETED is not a server job status; finished work
    // waiting on review arrives as PENDING_REVIEW.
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

class _SignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 't',
    refreshToken: 'r',
    user: User(
      id: 'tech-17',
      email: 'omar@test.ae',
      displayName: 'Omar Haddad',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      Membership(
        workshopId: 'ws-1',
        workshopName: 'Al Quoz Auto Care',
        role: Role.technician,
      ),
    ],
  );
}

Future<void> _pumpBay(
  WidgetTester tester, {
  required Future<JobSummaryPage> Function(TechnicianJobsQuery q) onPage,
  Future<List<ReferenceRecord>> Function()? onStatuses,
  AuthController Function()? auth,
  Size size = const Size(390, 844),
  bool online = true,
  bool rtl = false,
  double scale = 1.0,
  bool withRouter = false,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final store = OfflineStore(
    OfflineDatabase(NativeDatabase.memory()),
    strictScope: false,
  );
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
      code: 'PENDING_REVIEW',
      labelKey: 'statusPendingReview',
      selectable: false,
      order: 3,
    ),
  ];

  final overrides = [
    if (auth != null) authControllerProvider.overrideWith(auth),
    offlineStoreProvider.overrideWithValue(store),
    technicianJobPageProvider.overrideWith((ref, q) => onPage(q)),
    statusesProvider('job').overrideWith(
      (ref) =>
          onStatuses != null ? onStatuses() : Future.value(defaultStatuses),
    ),
    connectivityProvider.overrideWith((ref) => Stream.value(online)),
    syncQueueStatusProvider.overrideWith(
      (ref) async => const SyncQueueStatus(pending: 0, failed: 0, conflicts: 0),
    ),
    pendingOperationsProvider.overrideWith((ref) async => const []),
  ];

  final home = Directionality(
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    child: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: TechnicianBayPage(now: _pinnedNow)),
      ),
    ),
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_bundle),
        child: withRouter
            ? MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: buildTorqueTheme(AppTheme.light),
                routerConfig: GoRouter(
                  initialLocation: '/',
                  routes: [
                    GoRoute(path: '/', builder: (_, _) => home),
                    GoRoute(
                      path: '/jobs/:id',
                      builder: (context, state) => Scaffold(
                        body: Text('JOB_PAGE ${state.pathParameters['id']}'),
                      ),
                    ),
                    GoRoute(
                      path: '/inbox',
                      builder: (_, _) =>
                          const Scaffold(body: Text('INBOX_PAGE')),
                    ),
                  ],
                ),
              )
            : MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildTorqueTheme(AppTheme.light),
                home: home,
              ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

JobSummaryPage _pageOf(List<JobSummary> jobs, TechnicianJobsQuery q) =>
    JobSummaryPage(
      items: jobs,
      page: 0,
      size: q.size,
      total: jobs.length,
      totalPages: 1,
    );

void main() {
  testWidgets('renders live car, compact grid, and exact shift counts', (
    tester,
  ) async {
    final jobs = _sampleJobs();
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));

    expect(find.byKey(const Key('bay_live_tile')), findsOneWidget);
    expect(find.byKey(const Key('bay_agenda_job-2')), findsOneWidget);
    expect(find.byKey(const Key('bay_agenda_job-3')), findsOneWidget);
    expect(find.text('Continue inspection'), findsOneWidget);
    expect(find.text('12 of 30'), findsOneWidget);
    expect(find.byKey(const Key('bay-kpi-strip')), findsOneWidget);
    expect(find.text('JOBS'), findsOneWidget);
    expect(find.text('OVERDUE'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('bay-kpi-strip')),
        matching: find.text('4'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('bay-kpi-strip')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    expect(find.text('Done today · 1'), findsOneWidget);
    for (final widget in tester.widgetList<Text>(find.byType(Text))) {
      expect(widget.data ?? '', isNot(startsWith('technician')));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('tap live primary and grid tile open the job', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      withRouter: true,
      onPage: (q) async => _pageOf(jobs, q),
    );

    await tester.tap(find.text('Continue inspection'));
    await tester.pumpAndSettle();
    expect(find.text('JOB_PAGE job-live'), findsOneWidget);
  });

  testWidgets('grid tile tap opens the job', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      withRouter: true,
      onPage: (q) async => _pageOf(jobs, q),
    );

    await tester.tap(find.byKey(const Key('bay_agenda_job-2')));
    await tester.pumpAndSettle();
    expect(find.text('JOB_PAGE job-2'), findsOneWidget);
  });

  testWidgets('bell opens the inbox route', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      withRouter: true,
      onPage: (q) async => _pageOf(jobs, q),
    );

    await tester.tap(find.byKey(const Key('bay-bell-button')));
    await tester.pumpAndSettle();
    expect(find.text('INBOX_PAGE'), findsOneWidget);
  });

  testWidgets('filter sheet applies served status and badges the trigger', (
    tester,
  ) async {
    var currentStatus = '';
    await _pumpBay(
      tester,
      onPage: (q) async {
        currentStatus = q.status ?? '';
        return _pageOf(_sampleJobs(), q);
      },
    );

    await tester.tap(find.byKey(const Key('bay-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text('Status'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('Assigned').last,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Assigned').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(currentStatus, 'ASSIGNED');
    // Badge count 1 sits on the filter trigger.
    expect(find.text('1'), findsWidgets);
    expect(find.byKey(const Key('bay-filter-button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('done row opens the done view with green pill and time', (
    tester,
  ) async {
    final jobs = _sampleJobs();
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));

    await tester.ensureVisible(find.text('Done today · 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done today · 1'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('bay_done_job-done')), findsOneWidget);
    expect(find.text('Pending review'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('statuses loading never renders a raw code', (tester) async {
    final jobs = _sampleJobs();
    final pending = Completer<List<ReferenceRecord>>();
    await _pumpBay(
      tester,
      onStatuses: () => pending.future,
      onPage: (q) async => _pageOf(jobs, q),
    );
    expect(find.text('ASSIGNED'), findsNothing);
    expect(find.text('—'), findsWidgets);
  });

  testWidgets('wide layout keeps the KPI strip', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      size: const Size(1440, 900),
      onPage: (q) async => _pageOf(jobs, q),
    );
    expect(find.byKey(const Key('bay-kpi-strip')), findsOneWidget);
    expect(find.text('JOBS'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
    expect(
      find.text('Offline. Changes are saved on this phone.'),
      findsOneWidget,
    );
    // No jobs: no ready/active/done groups to summarize.
    expect(find.byKey(const Key('bay-group-summary')), findsNothing);
    // Shift header + KPI strip stay with real zeroes.
    expect(find.byKey(const Key('bay-kpi-strip')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('bay-kpi-strip')),
        matching: find.text('0'),
      ),
      findsNWidgets(4),
    );
  });

  testWidgets('offline line shows with loaded jobs too', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      online: false,
      onPage: (q) async => _pageOf(jobs, q),
    );
    expect(
      find.text('Offline. Changes are saved on this phone.'),
      findsWidgets,
    );
    expect(find.byKey(const Key('bay_live_tile')), findsOneWidget);
  });

  testWidgets('error state renders Retry', (tester) async {
    await _pumpBay(
      tester,
      onPage: (q) => Future<JobSummaryPage>.error(Exception('boom')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('loading state shows skeletons', (tester) async {
    final gate = Completer<JobSummaryPage>();
    await _pumpBay(tester, onPage: (q) => gate.future);
    expect(find.byType(TorqueSkeleton), findsWidgets);
    gate.complete(
      const JobSummaryPage(
        items: [],
        page: 0,
        size: 20,
        total: 0,
        totalPages: 1,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('targets meet glove minimums', (tester) async {
    final jobs = _sampleJobs();
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));

    final primary = find.byWidgetPredicate(
      (w) => w is TorqueButton && w.label == 'Continue inspection',
    );
    expect(tester.getSize(primary).height, greaterThanOrEqualTo(56.0));
    expect(
      tester.getSize(find.byKey(const Key('bay-filter-button'))).height,
      greaterThanOrEqualTo(48.0),
    );
    expect(
      tester.getSize(find.byKey(const Key('bay-bell-button'))).height,
      greaterThanOrEqualTo(48.0),
    );
    expect(
      tester.getSize(find.byKey(const Key('bay_agenda_job-2'))).height,
      greaterThanOrEqualTo(48.0),
    );
  });

  testWidgets('D1: 60-job fixture paginates beyond 50 without duplicates', (
    tester,
  ) async {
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
    expect(find.byKey(const Key('bay_agenda_job-1')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('bay_end_rule')),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(requestedPages, contains(1));

    // Later-today caps at 5 rows; expanding reveals the rest.
    await tester.ensureVisible(find.byKey(const Key('bay-later-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bay-later-more')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('bay_agenda_job-19')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('bay_agenda_job-19')), findsOneWidget);
  });

  testWidgets('D2: 1024 and 1180 render the board without exceptions', (
    tester,
  ) async {
    final jobs = _sampleJobs();
    Future<JobSummaryPage> load(TechnicianJobsQuery q) async =>
        _pageOf(jobs, q);

    await _pumpBay(tester, size: const Size(1024, 768), onPage: load);
    expect(find.byKey(const Key('bay_live_tile')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _pumpBay(tester, size: const Size(1180, 768), onPage: load);
    expect(find.byKey(const Key('bay_live_tile')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '200% text scale and RTL at 390 do not overflow and show full status',
    (tester) async {
      final jobs = _sampleJobs();
      await _pumpBay(
        tester,
        size: const Size(390, 844),
        rtl: true,
        scale: 2.0,
        onPage: (q) async => _pageOf(jobs, q),
      );
      expect(find.text('Assigned'), findsWidgets);
      expect(
        tester.getSize(find.byKey(const Key('bay_agenda_job-2'))).width,
        greaterThan(300.0),
      );
      final plateText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('bay_agenda_job-2')),
          matching: find.textContaining('DXB-88210'),
        ),
      );
      expect(plateText.maxLines, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('RTL aligns live and compact vehicle titles to the right', (
    tester,
  ) async {
    final jobs = _sampleJobs();
    await _pumpBay(tester, rtl: true, onPage: (q) async => _pageOf(jobs, q));

    final liveTileRect = tester.getRect(find.byKey(const Key('bay_live_tile')));
    final liveTextRect = tester.getRect(find.text('Toyota Land Cruiser 2023'));
    // RTL Row mirrors: photo at right, text column at left; vehicle text
    // hugs the column's right (start) edge: tile.right - padding - photo - gap.
    expect(liveTextRect.right, closeTo(liveTileRect.right - 20 - 96 - 12, 2.0));

    final compactRect = tester.getRect(
      find.byKey(const Key('bay_agenda_job-2')),
    );
    final compactTextRect = tester.getRect(find.text('Nissan Patrol 2024'));
    // Agenda row mirrors in RTL: time(56) + gap(12) + photo(52) + gap(12)
    // sit at the right inside 12px padding; vehicle text hugs the text
    // column's right edge.
    expect(
      compactTextRect.right,
      closeTo(compactRect.right - 12 - 56 - 12 - 52 - 12, 2.0),
    );
  });

  // T2.5.1 count integrity: every section header count equals the number
  // of rows rendered under it, for 0 / 1 / 3 upcoming jobs.
  testWidgets('count integrity with one upcoming job', (tester) async {
    final jobs = _sampleJobs().sublist(0, 2); // live + 1 assigned
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));

    // NEXT header counts its single rendered row.
    expect(find.text('1 job'), findsOneWidget);
    expect(find.byKey(const Key('bay_agenda_job-2')), findsOneWidget);
    // Later-today section does not render at all.
    expect(find.text('Later today'), findsNothing);
  });

  testWidgets('count integrity with three upcoming jobs', (tester) async {
    final jobs = [
      ..._sampleJobs(),
      fixtures.jobSummary(
        id: 'job-4',
        reference: 'JOB-10488',
        status: 'ASSIGNED',
        vehicleMake: 'Kia',
        vehicleModel: 'Picanto',
        vehicleYear: 2023,
        vehiclePlate: 'DXB-77777',
        customerName: 'Sara Ali',
        scheduledAt: '2026-12-01T18:00:00+04:00',
        completedItems: 0,
        totalItems: 30,
      ),
    ];
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));

    // NEXT = 1 row ("1 job"); Later today = remaining 2 rows ("2 jobs").
    expect(find.text('1 job'), findsOneWidget);
    expect(find.text('2 jobs'), findsOneWidget);
    expect(find.byKey(const Key('bay_agenda_job-2')), findsOneWidget);
    expect(find.byKey(const Key('bay_agenda_job-3')), findsOneWidget);
    expect(find.byKey(const Key('bay_agenda_job-4')), findsOneWidget);
  });

  testWidgets('count integrity with zero upcoming jobs', (tester) async {
    final jobs = _sampleJobs().sublist(0, 1); // live only
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));

    expect(find.textContaining('NEXT'), findsNothing);
    expect(find.text('Later today'), findsNothing);
    expect(find.byKey(const Key('bay-kpi-strip')), findsOneWidget);
  });

  testWidgets('long vehicle and customer names fit the agenda row', (
    tester,
  ) async {
    final jobs = [
      _sampleJobs().first,
      fixtures.jobSummary(
        id: 'job-long',
        reference: 'JOB-10999',
        status: 'ASSIGNED',
        vehicleMake: 'Mercedes-Benz',
        vehicleModel: 'Sprinter 519 CDI LWB High Roof',
        vehicleYear: 2024,
        vehiclePlate: 'DXB-1234567',
        customerName: 'Mohammed bin Rashid Al Maktoum Trading LLC',
        scheduledAt: '2026-12-01T15:30:00+04:00',
        completedItems: 0,
        totalItems: 30,
      ),
    ];
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));

    expect(find.textContaining('Sprinter'), findsWidgets);
    expect(find.textContaining('Mohammed'), findsWidgets);
    expect(find.textContaining('DXB-1234567'), findsWidgets);
    final row = tester.getSize(find.byKey(const Key('bay_agenda_job-long')));
    expect(row.height, greaterThanOrEqualTo(88.0));
    expect(tester.takeException(), isNull);
  });

  // T3.1 A: bay scroll bottom inset (dock + strip + 16) keeps the last
  // agenda row entirely above the shell footer's top edge.
  testWidgets('agenda last row clears shell footer at scroll end', (
    tester,
  ) async {
    final jobs = _sampleJobs();
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));
    await tester.pumpAndSettle();

    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();

    const footerTop = 844 - TorqueTokens.dockHeight - 44;
    final rowRect = tester.getRect(find.byKey(const Key('bay_agenda_job-3')));
    expect(rowRect.bottom, lessThanOrEqualTo(footerTop));
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded done last row clears shell footer at scroll end', (
    tester,
  ) async {
    final jobs = _sampleJobs();
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.textContaining('Done today'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Done today'));
    await tester.pumpAndSettle();
    expect(find.byType(BayDoneRow), findsWidgets);

    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();

    const footerTop = 844 - TorqueTokens.dockHeight - 44;
    final rowRect = tester.getRect(find.byType(BayDoneRow).last);
    expect(rowRect.bottom, lessThanOrEqualTo(footerTop));
    expect(tester.takeException(), isNull);
  });

  testWidgets('board groups show honest ready/active/done counts', (
    tester,
  ) async {
    final jobs = _sampleJobs();
    await _pumpBay(tester, onPage: (q) async => _pageOf(jobs, q));

    expect(find.byKey(const Key('bay-group-summary')), findsOneWidget);
    // 1 IN_PROGRESS, 2 ASSIGNED, 1 PENDING_REVIEW - from the same buckets
    // as the rendered rows.
    expect(find.text('1 in progress'), findsOneWidget);
    expect(find.text('2 to start'), findsOneWidget);
    expect(find.text('1 done'), findsOneWidget);
  });

  testWidgets('assigned workshop is read-only: no selector or switcher', (
    tester,
  ) async {
    final jobs = _sampleJobs();
    await _pumpBay(
      tester,
      size: const Size(1024, 768),
      auth: _SignedIn.new,
      onPage: (q) async => _pageOf(jobs, q),
    );

    expect(find.textContaining('Al Quoz Auto Care'), findsWidgets);
    // 2026-12-16: technicians never switch; the surface has no selector.
    expect(find.byWidgetPredicate((w) => w is PopupMenuButton), findsNothing);
    expect(find.byWidgetPredicate((w) => w is DropdownButton), findsNothing);
    await tester.tap(
      find.textContaining('Al Quoz Auto Care').first,
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Al Quoz Auto Care'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
