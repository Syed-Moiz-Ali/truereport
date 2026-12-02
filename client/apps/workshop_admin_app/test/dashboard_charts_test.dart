import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/dashboard/widgets/dashboard_flow.dart';
import 'package:workshop_admin_app/src/features/dashboard/widgets/dashboard_quality.dart';
import 'package:workshop_admin_app/src/features/dashboard/widgets/dashboard_templates.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

void main() {
  setUpAll(() {
    setRemoteEnglish(const <String, String>{
      'dashFlowTitle': 'Job flow',
      'dashFlowSubtitle': 'Created vs published per day',
      'dashFlowCreated': 'Created',
      'dashFlowPublished': 'Published',
      'dashFlowEmpty': 'No activity yet',
      'dashRange7': '7D',
      'dashRange14': '14D',
      'dashRange30': '30D',
      'dashTurnaround': 'Avg turnaround',
      'dashTurnaroundValue': '{hours}h',
      'dashQuality': 'Avg score',
      'dashQualityValue': '{score}/100',
    });
  });
  tearDownAll(clearRemoteEnglish);

  test('WorkshopDashboard.fromJson parses quality grades, safetyCappedJobs, deltas, and topTemplates', () {
    final dash = WorkshopDashboard.fromJson(<String, dynamic>{
      'days': 14,
      'generatedAt': '2026-12-02T10:00:00Z',
      'today': <String, dynamic>{'date': '2026-12-02', 'created': 3, 'published': 2},
      'previousCreated': 10,
      'previousPublished': 8,
      'trend': <Map<String, dynamic>>[
        <String, dynamic>{'date': '2026-12-01', 'created': 4, 'published': 3},
        <String, dynamic>{'date': '2026-12-02', 'created': 3, 'published': 2},
      ],
      'turnaround': <String, dynamic>{'averageMinutes': 135, 'sampleSize': 5},
      'quality': <String, dynamic>{
        'averageScore': 86,
        'scoredJobs': 5,
        'safetyCappedJobs': 1,
        'grades': <Map<String, dynamic>>[
          <String, dynamic>{'grade': 'A', 'count': 3},
          <String, dynamic>{'grade': 'B', 'count': 2},
        ],
      },
      'staff': <String, dynamic>{'technicians': 3, 'withOpenJobs': 2, 'top': <dynamic>[]},
      'customers': <String, dynamic>{'served': 5, 'repeat': 1, 'top': <dynamic>[]},
      'reports': <String, dynamic>{
        'versions': 5,
        'published': 5,
        'documents': 5,
        'readyDocuments': 5,
        'failedDocuments': 0,
        'exportBytes': 102400,
        'activeLinks': 4,
        'revokedLinks': 0,
      },
      'topTemplates': <Map<String, dynamic>>[
        <String, dynamic>{
          'templateId': 'tpl-1',
          'name': 'Full Pre-Purchase',
          'jobs': 9,
          'published': 7,
        },
      ],
      'activity': <dynamic>[],
    });

    expect(dash.previousCreated, 10);
    expect(dash.previousPublished, 8);
    expect(dash.quality.safetyCappedJobs, 1);
    expect(dash.quality.grades.length, 2);
    expect(dash.topTemplates.single.name, 'Full Pre-Purchase');
    expect(dash.topTemplates.single.published, 7);
  });

  testWidgets('DashboardQualityCard, DashboardTemplatesCard, and DashboardFlowCard render & toggle', (
    tester,
  ) async {
    const dash = WorkshopDashboard(
      days: 14,
      generatedAt: '2026-12-02T10:00:00Z',
      today: DashboardFlow(date: '2026-12-02', created: 4, published: 3),
      previousCreated: 4,
      previousPublished: 2,
      trend: [
        DashboardFlow(date: '2026-12-01', created: 3, published: 2),
        DashboardFlow(date: '2026-12-02', created: 4, published: 3),
      ],
      turnaround: DashboardTurnaround(averageMinutes: 95, sampleSize: 5),
      quality: DashboardQuality(
        averageScore: 88,
        scoredJobs: 5,
        safetyCappedJobs: 1,
        grades: [
          DashboardGradeCount(grade: 'A', count: 3),
          DashboardGradeCount(grade: 'B', count: 2),
        ],
      ),
      staff: DashboardStaff(technicians: 2, withOpenJobs: 2, top: []),
      customers: DashboardCustomers(served: 4, repeat: 1, top: []),
      reports: DashboardReports(
        versions: 5,
        published: 5,
        documents: 5,
        readyDocuments: 5,
        failedDocuments: 0,
        exportBytes: 1024,
        activeLinks: 3,
        revokedLinks: 0,
      ),
      topTemplates: [
        DashboardTemplateUsage(
          templateId: 'tpl-1',
          name: 'Comprehensive 120-Point',
          jobs: 7,
          published: 5,
        ),
      ],
      activity: [],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                DashboardFlowCard(
                  data: dash,
                  days: 14,
                  onDaysChanged: (_) {},
                ),
                DashboardQualityCard(
                  quality: dash.quality,
                  turnaround: dash.turnaround,
                  days: 14,
                ),
                DashboardTemplatesCard(
                  templates: dash.topTemplates,
                  days: 14,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Quality & Turnaround'), findsOneWidget);
    expect(find.text('88'), findsOneWidget);
    expect(find.text('1h 35m'), findsOneWidget);
    expect(find.text('1 capped'), findsOneWidget);
    expect(find.text('Top Templates'), findsOneWidget);
    expect(find.text('Comprehensive 120-Point'), findsOneWidget);
    expect(find.text('+75%'), findsOneWidget);

    // Toggle to Area trend mode
    await tester.tap(find.byIcon(Icons.show_chart_rounded));
    await tester.pump();
  });
}
