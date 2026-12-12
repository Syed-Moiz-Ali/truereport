import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/features/overview/overview_page.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> _messages = <String, String>{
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

void main() {
  testWidgets('shows loading skeleton while counts are loading', (
    tester,
  ) async {
    final completer = Completer<CleanJobCounts>();
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(
        countsOverride: cleanJobCountsProvider.overrideWith(
          (ref) => completer.future,
        ),
      ),
      child: const Scaffold(body: OverviewPage()),
    );

    expect(find.byType(WsSkeleton), findsWidgets);
  });

  testWidgets('shows error and retries successfully', (tester) async {
    var shouldFail = true;
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(
        countsOverride: cleanJobCountsProvider.overrideWith((ref) async {
          if (shouldFail) {
            throw Exception('network down');
          }
          return fixtureCounts;
        }),
      ),
      child: const Scaffold(body: OverviewPage()),
    );

    expect(find.byType(WsError), findsOneWidget);
    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.byType(WsError), findsNothing);
    expect(find.text('Needs you'), findsOneWidget);
  });

  testWidgets('shows empty workshop state when counts.total is 0', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(counts: fixtureEmptyCounts),
      child: const Scaffold(body: OverviewPage()),
    );

    expect(find.byType(WsEmpty), findsOneWidget);
    expect(find.text('Floor is empty'), findsOneWidget);
  });

  testWidgets('failed insights does not blank job counters', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(
        dashboard14Override: workshopDashboardProvider(14).overrideWith(
          (ref) async {
            throw Exception('insights unavailable');
          },
        ),
      ),
      child: const Scaffold(body: OverviewPage()),
    );

    expect(find.byType(WsBanner), findsOneWidget);
    expect(find.text('Needs you'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('shows No data when turnaround sampleSize is 0 and opens jobs on pending tap', (
    tester,
  ) async {
    var openedJobs = 0;
    final zeroSampleDash = WorkshopDashboard(
      days: fixtureDashboard.days,
      generatedAt: fixtureDashboard.generatedAt,
      today: fixtureDashboard.today,
      previousCreated: fixtureDashboard.previousCreated,
      previousPublished: fixtureDashboard.previousPublished,
      trend: fixtureDashboard.trend,
      turnaround: const DashboardTurnaround(averageMinutes: null, sampleSize: 0),
      quality: fixtureDashboard.quality,
      staff: fixtureDashboard.staff,
      customers: fixtureDashboard.customers,
      reports: fixtureDashboard.reports,
      topTemplates: fixtureDashboard.topTemplates,
      activity: fixtureDashboard.activity,
    );

    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(dashboard: zeroSampleDash),
      child: Scaffold(
        body: OverviewPage(onOpenJobs: () => openedJobs++),
      ),
    );

    expect(find.text('No data'), findsWidgets);
    expect(find.byKey(const Key('overview-flow-legend')), findsOneWidget);
    expect(find.textContaining('Last ${wsLtr('14')} days'), findsOneWidget);

    final statsWrap = find.byKey(const Key('overview-needs-you-stats'));
    expect(statsWrap, findsOneWidget);
    expect(
      find.descendant(of: statsWrap, matching: find.byType(WsStat)),
      findsNWidgets(3),
    );
    expect(
      find.descendant(of: statsWrap, matching: find.byType(InkWell)),
      findsNWidgets(2),
    );

    for (final textWidget in tester.widgetList<Text>(find.byType(Text))) {
      final value = textWidget.data ?? '';
      expect(
        RegExp(r'\b\d{4}-\d{2}-\d{2}\b').hasMatch(value),
        isFalse,
        reason: 'Raw ISO date: $value',
      );
      expect(value.contains('1970'), isFalse, reason: 'Epoch fallback: $value');
    }

    expect(find.textContaining('TR-2026-0412'), findsWidgets);
    await tester.tap(find.textContaining('Toyota Land Cruiser').first);
    await tester.pumpAndSettle();
    expect(openedJobs, 1);
  });

  testWidgets('quality shows dashNoScoredJobs when all grades are zero', (
    tester,
  ) async {
    final zeroGradesDash = WorkshopDashboard(
      days: fixtureDashboard.days,
      generatedAt: fixtureDashboard.generatedAt,
      today: fixtureDashboard.today,
      previousCreated: fixtureDashboard.previousCreated,
      previousPublished: fixtureDashboard.previousPublished,
      trend: fixtureDashboard.trend,
      turnaround: fixtureDashboard.turnaround,
      quality: const DashboardQuality(
        averageScore: null,
        scoredJobs: 0,
        safetyCappedJobs: 0,
        grades: <DashboardGradeCount>[
          DashboardGradeCount(grade: 'A', count: 0),
          DashboardGradeCount(grade: 'B', count: 0),
        ],
      ),
      staff: fixtureDashboard.staff,
      customers: fixtureDashboard.customers,
      reports: fixtureDashboard.reports,
      topTemplates: fixtureDashboard.topTemplates,
      activity: fixtureDashboard.activity,
    );

    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(dashboard: zeroGradesDash),
      child: const Scaffold(body: OverviewPage()),
    );

    expect(find.text('No scored jobs yet'), findsOneWidget);
    expect(find.textContaining('A: 0'), findsNothing);
    expect(find.textContaining('B: 0'), findsNothing);
  });

  testWidgets('pending row puts status pill in meta line at 390', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: _messages,
      overrides: workshopOverrides(),
      child: const Scaffold(body: OverviewPage()),
    );

    final rowFinder = find.ancestor(
      of: find.textContaining('Toyota Land Cruiser').first,
      matching: find.byType(WsRowTile),
    );
    final row = tester.widget<WsRowTile>(rowFinder);
    expect(row.trailing, isNull);
    expect(
      find.descendant(
        of: rowFinder,
        matching: find.byType(WsPill),
      ),
      findsOneWidget,
    );
  });

  testWidgets('three hero stats render on one Row at 390 without Wrap or clipping', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: _messages,
      overrides: workshopOverrides(),
      child: const Scaffold(body: OverviewPage()),
    );

    final statsRow = find.byKey(const Key('overview-needs-you-stats'));
    expect(statsRow, findsOneWidget);
    expect(tester.widget<Widget>(statsRow), isA<Row>());
    expect(
      find.descendant(of: statsRow, matching: find.byType(Wrap)),
      findsNothing,
    );

    final statFinder = find.descendant(
      of: statsRow,
      matching: find.byType(WsStat),
    );
    expect(statFinder, findsNWidgets(3));

    final tops = <double>[
      for (var i = 0; i < 3; i++) tester.getTopLeft(statFinder.at(i)).dy,
    ];
    expect(tops.toSet().length, 1);

    for (final text in tester.widgetList<Text>(
      find.descendant(of: statFinder, matching: find.byType(Text)),
    )) {
      final box = tester.renderObject<RenderBox>(find.byWidget(text));
      final painter = TextPainter(
        text: TextSpan(text: text.data, style: text.style),
        textDirection: TextDirection.ltr,
        maxLines: text.maxLines,
      )..layout(maxWidth: box.size.width);
      expect(
        painter.didExceedMaxLines,
        isFalse,
        reason: 'Hero stat label clipped: ${text.data}',
      );
    }
  });
}
