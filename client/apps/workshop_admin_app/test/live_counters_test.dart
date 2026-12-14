/// FULLTEST S8: dynamic counters are polite live regions.
///
/// Each test finds the live region, asserts its label carries the localized
/// label plus the value the UI shows, changes the fixture value, and asserts
/// exactly one announcement. The visible text is excluded from semantics, so
/// it never appears as a second, plain label.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/dispatch/dispatch_queue.dart';
import 'package:workshop_admin_app/src/features/overview/overview_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_tab.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import 'support/live_region_probe.dart';
import 'support/overrides.dart';
import 'support/shot.dart';

const Map<String, String> _overviewMessages = <String, String>{
  'dashboardTab': 'Overview',
  'dashNeedsYou': 'Needs you',
  'dashFloorLabel': 'On the floor',
  'dashUpdatedAgo': 'Updated {relative}',
  'dashNoData': 'No data',
  'dashNoScoredJobs': 'No scored jobs yet',
  'dashLastDays': 'Last {count} days',
  'dashRange7': '7D',
  'dashRange14': '14D',
  'dashRange30': '30D',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'dashViewAll': 'View all',
  'dashPendingReviews': 'Pending reviews',
  'jobsStatusRejected': 'Rejected',
  'dashDocumentsFailed': 'Documents failed',
  'dashActiveLinks': 'Active public links',
  'dashNothingWaiting': 'Nothing waiting for you',
  'dashboardToday': 'Today',
  'dashFlowCreated': 'Created',
  'dashFlowPublished': 'Published',
  'statusInProgress': 'In progress',
  'statusAssigned': 'Assigned',
  'statusPendingReview': 'Pending review',
  'statusApproved': 'Approved',
  'statusPublished': 'Published',
  'dashFlowTitle': 'Job flow',
  'dashFlowSubtitle': 'Created and published per day',
  'dashFlowEmpty': 'No activity in this range',
  'dashPreviousPeriod': 'vs {count} previous',
  'dashTurnaround': 'Average turnaround',
  'dashScoredJobs': '{count} scored jobs',
  'dashQuality': 'Average score',
  'dashQualityValue': '{score} / 100',
  'dashSafetyCapped': '{count} safety-capped',
  'dashStaffTitle': 'Staff',
  'dashStaffTechnicians': '{count} technicians',
  'dashWithOpenJobs': '{count} with open jobs',
  'dashStaffOpen': '{count} open',
  'dashStaffCompleted': '{count} done',
  'dashStaffEmpty': 'No open assignments',
  'templatesTab': 'Templates',
  'jobsTab': 'Jobs',
  'dashCustomersTitle': 'Customers',
  'dashCustomersServed': 'Served',
  'dashCustomersRepeat': 'Repeat',
  'dashCustomersEmpty': 'No customers in this range',
  'dashReportsTitle': 'Reports & delivery',
  'dashReportVersions': 'Report versions',
  'dashPublishedReports': 'Published reports',
  'dashDocumentsReady': 'Documents ready',
  'dashDocumentsTotal': '{ready}/{total} ready',
  'dashRevokedLinks': 'Revoked links',
  'dashExports': 'Exports',
  'dashActivityTitle': 'Recent activity',
  'dashActivityEmpty': 'No activity yet',
  'dashFloorEmpty': 'Floor is empty',
  'dashFloorEmptyBody': 'Create your first inspection job to get started.',
  'error': 'Could not load data',
  'retry': 'Retry',
};

const Map<String, String> _queueMessages = <String, String>{
  'jobsTab': 'Jobs',
  'jobsCountSummary': '{total} jobs · {review} need review',
  'jobsQueueSubtitle': 'Workshop dispatch queue',
  'newJob': 'New job',
  'search': 'Search',
  'filterAll': 'All',
  'retry': 'Refresh',
  'retryAction': 'Retry',
  'commonLoadFailed': 'Could not load jobs.',
  'jobsNoJobsInView': 'No jobs in this view',
  'noResults': 'No matching results.',
  'jobsClearFilters': 'Clear filters',
  'jobsEmptyFirstUseTitle': 'No jobs yet',
  'jobsEmptyFirstUseBody': 'Create the first job to start the queue.',
  'jobsCreateCta': 'Create job',
  'jobsPageRange': '{start}–{end} of {total}',
  'commonPrevious': 'Previous',
  'commonNext': 'Next',
  'unassigned': 'Unassigned',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'statusDraft': 'Draft',
  'statusScheduled': 'Scheduled',
  'statusAssigned': 'Assigned',
  'statusInProgress': 'In progress',
  'statusPendingReview': 'Pending review',
  'statusApproved': 'Approved',
  'statusPublished': 'Published',
  'statusRejected': 'Rejected',
  'statusCancelled': 'Cancelled',
  'statusClosed': 'Closed',
};

const Map<String, String> _staffMessages = <String, String>{
  'staffTitle': 'Staff',
  'staffCountSummary': '{count} members · {active} active',
  'staffNoResults': 'No staff match these filters',
  'staffAdd': 'Add staff',
  'search': 'Search',
  'filterAll': 'All',
  'jobsClearFilters': 'Clear filters',
  'noTechnicians': 'No staff members yet.',
  'commonLoadFailed': 'Could not load.',
  'retryAction': 'Retry',
  'roleTechnician': 'Technician',
  'roleWorkshopAdmin': 'Workshop Admin',
  'statusActive': 'Active',
  'statusDisabled': 'Disabled',
};

const List<ReferenceRecord> _roles = <ReferenceRecord>[
  ReferenceRecord(
    code: 'TECHNICIAN',
    labelKey: 'roleTechnician',
    tone: 'neutral',
    order: 1,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'WORKSHOP_ADMIN',
    labelKey: 'roleWorkshopAdmin',
    tone: 'info',
    order: 2,
    selectable: true,
  ),
];

const List<StaffMember> _members = <StaffMember>[
  StaffMember(
    userId: 'ws-admin-1',
    displayName: 'Nora Al Mansoor',
    emailMasked: 'n***@alrashid.ae',
    role: 'WORKSHOP_ADMIN',
    status: 'ACTIVE',
  ),
  StaffMember(
    userId: 'tech-1',
    displayName: 'Tariq Hassan',
    emailMasked: 't***@alrashid.ae',
    role: 'TECHNICIAN',
    status: 'ACTIVE',
  ),
  StaffMember(
    userId: 'tech-2',
    displayName: 'Sami Haddad',
    emailMasked: 's***@alrashid.ae',
    role: 'TECHNICIAN',
    status: 'ACTIVE',
  ),
];

class _Mutable<T> extends Notifier<T> {
  _Mutable(this._initial);

  final T _initial;

  @override
  T build() => _initial;

  void set(T value) => state = value;
}

NotifierProvider<_Mutable<T>, T> _mutableState<T>(T initial) =>
    NotifierProvider<_Mutable<T>, T>(() => _Mutable<T>(initial));

CleanJobCounts _countsWith({
  int draft = 2,
  int pendingReview = 3,
  int total = 39,
}) {
  return CleanJobCounts(
    draft: draft,
    scheduled: 4,
    assigned: 3,
    inProgress: 5,
    pendingReview: pendingReview,
    approved: 2,
    published: 18,
    rejected: 1,
    cancelled: 1,
    total: total,
  );
}

WorkshopDashboard _dashboardWithReports(DashboardReports reports) {
  return WorkshopDashboard(
    days: fixtureDashboard.days,
    generatedAt: fixtureDashboard.generatedAt,
    today: fixtureDashboard.today,
    previousCreated: fixtureDashboard.previousCreated,
    previousPublished: fixtureDashboard.previousPublished,
    trend: fixtureDashboard.trend,
    turnaround: fixtureDashboard.turnaround,
    quality: fixtureDashboard.quality,
    staff: fixtureDashboard.staff,
    customers: fixtureDashboard.customers,
    reports: reports,
    topTemplates: fixtureDashboard.topTemplates,
    activity: fixtureDashboard.activity,
  );
}

void main() {
  testWidgets(
    'WsLiveCounter announces one labelled update and hides the text',
    (tester) async {
      final handle = tester.ensureSemantics();
      final value = ValueNotifier<int>(3);
      addTearDown(value.dispose);
      await pumpShot(
        tester,
        messages: const <String, String>{},
        child: ValueListenableBuilder<int>(
          valueListenable: value,
          builder: (context, n, _) => WsLiveCounter(
            key: const Key('live-counter'),
            label: 'Jobs',
            value: '$n',
            child: Text('$n', key: const Key('visible-value')),
          ),
        ),
      );
      final probe = LiveRegionProbe(tester)..start();

      expectLiveRegion(
        tester,
        find.byKey(const Key('live-counter')),
        'Jobs: 3',
      );
      expect(
        probe.plainLabels(),
        isNot(contains('3')),
        reason: 'the visible Text must be excluded from semantics',
      );

      value.value = 5;
      await tester.pump();

      expect(probe.take(), <String>['Jobs: 5']);
      handle.dispose();
    },
  );

  testWidgets('overview hero counters are live and change once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final counts = _mutableState<CleanJobCounts>(fixtureCounts);
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _overviewMessages,
      overrides: workshopOverrides(
        countsOverride: cleanJobCountsProvider.overrideWith(
          (ref) async => ref.watch(counts),
        ),
      ),
      child: const Scaffold(body: OverviewPage()),
    );
    final probe = LiveRegionProbe(tester)..start();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(OverviewPage)),
    );

    final hero = find.byKey(const Key('overview-needs-you-stats'));
    for (final label in <String>[
      'Pending reviews: ${wsLtr('3')}',
      'Rejected: ${wsLtr('1')}',
      'Documents failed: ${wsLtr('1')}',
    ]) {
      expectLiveRegion(
        tester,
        find.descendant(of: hero, matching: find.bySemanticsLabel(label)),
        label,
      );
    }

    container.read(counts.notifier).set(_countsWith(pendingReview: 4));
    await tester.pumpAndSettle();

    expect(probe.take(), <String>['Pending reviews: ${wsLtr('4')}']);
    handle.dispose();
  });

  testWidgets('overview report readiness counter is live and changes once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final dashboard = _mutableState<WorkshopDashboard>(fixtureDashboard);
    await pumpShot(
      tester,
      // Tall enough that the reports surface is inside the semantics viewport.
      size: const Size(1280, 2400),
      messages: _overviewMessages,
      overrides: workshopOverrides(
        dashboard14Override: workshopDashboardProvider(14)
            .overrideWith((ref) async => ref.watch(dashboard)),
      ),
      child: const Scaffold(body: OverviewPage()),
    );
    final probe = LiveRegionProbe(tester)..start();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(OverviewPage)),
    );

    final readyLine = 'Documents ready: ${wsLtr('17')}/${wsLtr('18')} ready';
    expectLiveRegion(tester, find.bySemanticsLabel(readyLine), readyLine);

    container
        .read(dashboard.notifier)
        .set(
          _dashboardWithReports(
            const DashboardReports(
              versions: 21,
              published: 18,
              documents: 18,
              readyDocuments: 18,
              failedDocuments: 1,
              exportBytes: 25794969,
              activeLinks: 12,
              revokedLinks: 2,
            ),
          ),
        );
    await tester.pumpAndSettle();

    expect(probe.take(), <String>[
      'Documents ready: ${wsLtr('18')}/${wsLtr('18')} ready',
    ]);
    handle.dispose();
  });

  testWidgets('jobs queue count summary and status chips are live', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final counts = _mutableState<CleanJobCounts>(fixtureCounts);
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _queueMessages,
      overrides: workshopOverrides(
        countsOverride: cleanJobCountsProvider.overrideWith(
          (ref) async => ref.watch(counts),
        ),
        jobsOverride: cleanJobsProvider.overrideWith(
          (ref, key) async => JobPage(
            items: fixturePendingJobs.items,
            page: 0,
            size: 20,
            total: 39,
            totalPages: 2,
          ),
        ),
      ),
      child: const Scaffold(body: DispatchQueuePage()),
    );
    final probe = LiveRegionProbe(tester)..start();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DispatchQueuePage)),
    );

    expectLiveRegion(
      tester,
      find.byKey(const Key('jobs-count-summary')),
      '${wsLtr('39')} jobs · ${wsLtr('3')} need review',
    );
    expectLiveRegion(
      tester,
      find.bySemanticsLabel('All \u206639\u2069'),
      'All \u206639\u2069',
    );
    expectLiveRegion(
      tester,
      find.bySemanticsLabel('Draft \u20662\u2069'),
      'Draft \u20662\u2069',
    );

    container.read(counts.notifier).set(_countsWith(draft: 3));
    await tester.pumpAndSettle();

    expect(probe.take(), <String>['Draft \u20663\u2069']);
    handle.dispose();
  });

  testWidgets('staff count summary and role chips are live', (tester) async {
    final handle = tester.ensureSemantics();
    final members = _mutableState<List<StaffMember>>(_members);
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: _staffMessages,
      overrides: [
        ...workshopOverrides(),
        staffProvider.overrideWith((ref) => ref.watch(members)),
        enumsProvider.overrideWith((ref, code) async {
          if (code == 'role') return _roles;
          return const <ReferenceRecord>[];
        }),
      ],
      child: const Scaffold(body: StaffTab()),
    );
    final probe = LiveRegionProbe(tester)..start();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(StaffTab)),
    );

    expectLiveRegion(
      tester,
      find.byKey(const Key('staff-count-summary')),
      '${wsLtr('3')} members · ${wsLtr('3')} active',
    );
    expectLiveRegion(
      tester,
      find.bySemanticsLabel('Technician: 2'),
      'Technician: 2',
    );

    // A member leaves: only the active total in the summary changes.
    container.read(members.notifier).set(<StaffMember>[
      _members[0],
      _members[1],
      const StaffMember(
        userId: 'tech-2',
        displayName: 'Sami Haddad',
        emailMasked: 's***@alrashid.ae',
        role: 'TECHNICIAN',
        status: 'DISABLED',
      ),
    ]);
    await tester.pumpAndSettle();

    expect(probe.take(), <String>[
      '${wsLtr('3')} members · ${wsLtr('2')} active',
    ]);
    handle.dispose();
  });
}
