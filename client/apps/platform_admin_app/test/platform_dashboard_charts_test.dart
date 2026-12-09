import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/dashboard/dashboard_sections.dart';
import 'package:platform_admin_app/src/platform_dashboard_models.dart';

import 'support/overrides.dart';
import 'support/shot.dart';

void main() {
  test('PlatformDashboard.fromJson parses turnaround, quality grades, deltas, and topTemplates', () {
    final dash = PlatformDashboard.fromJson(<String, dynamic>{
      'days': 14,
      'generatedAt': '2026-12-03T07:00:00',
      'today': <String, dynamic>{'date': '2026-12-03', 'created': 5, 'published': 4},
      'previousCreated': 12,
      'previousPublished': 10,
      'trend': <Map<String, dynamic>>[
        <String, dynamic>{'date': '2026-12-02', 'created': 6, 'published': 5},
        <String, dynamic>{'date': '2026-12-03', 'created': 5, 'published': 4},
      ],
      'turnaround': <String, dynamic>{'averageMinutes': 140, 'sampleSize': 9},
      'quality': <String, dynamic>{
        'averageScore': 84,
        'scoredJobs': 9,
        'safetyCappedJobs': 2,
        'grades': <Map<String, dynamic>>[
          <String, dynamic>{'grade': 'A', 'count': 5},
          <String, dynamic>{'grade': 'B', 'count': 4},
        ],
      },
      'workshops': <String, dynamic>{
        'total': 4,
        'active': 3,
        'disabled': 1,
        'createdInRange': 1,
        'top': <dynamic>[],
      },
      'staff': <String, dynamic>{'admins': 3, 'technicians': 8, 'createdInRange': 2},
      'jobs': <String, dynamic>{
        'total': 20,
        'active': 7,
        'pendingReview': 2,
        'published': 11,
        'publishedInRange': 9,
        'byStatus': <String, dynamic>{'PUBLISHED': 11},
      },
      'config': <String, dynamic>{
        'templates': 3,
        'templateVersions': 5,
        'categories': 10,
        'items': 80,
        'languagesLive': 2,
        'languagesTranslating': 1,
        'languagesReview': 0,
        'languagesDraft': 0,
      },
      'reports': <String, dynamic>{
        'versions': 9,
        'published': 9,
        'documents': 9,
        'readyDocuments': 9,
        'failedDocuments': 0,
        'exportBytes': 204800,
        'activeLinks': 6,
        'revokedLinks': 0,
      },
      'topTemplates': <Map<String, dynamic>>[
        <String, dynamic>{
          'templateId': 'tpl-1',
          'name': 'Standard 90-Point',
          'jobs': 14,
          'published': 11,
        },
      ],
      'activity': <dynamic>[],
    });

    expect(dash.previousCreated, 12);
    expect(dash.previousPublished, 10);
    expect(dash.turnaround.averageMinutes, 140);
    expect(dash.quality.safetyCappedJobs, 2);
    expect(dash.quality.grades.length, 2);
    expect(dash.topTemplates.single.name, 'Standard 90-Point');
  });

  testWidgets('PlatformQualityCard, PlatformTopTemplatesCard, and PlatformFlowCard render & toggle', (
    tester,
  ) async {
    const dash = PlatformDashboard(
      days: 14,
      generatedAt: '2026-12-03T07:00:00',
      today: PlatformFlowDay(date: '2026-12-03', created: 5, published: 4),
      previousCreated: 4,
      previousPublished: 4,
      trend: [
        PlatformFlowDay(date: '2026-12-02', created: 4, published: 3),
        PlatformFlowDay(date: '2026-12-03', created: 5, published: 4),
      ],
      turnaround: PlatformTurnaround(averageMinutes: 125, sampleSize: 7),
      quality: PlatformQuality(
        averageScore: 87,
        scoredJobs: 7,
        safetyCappedJobs: 1,
        grades: [
          PlatformGradeCount(grade: 'A', count: 4),
          PlatformGradeCount(grade: 'B', count: 3),
        ],
      ),
      workshops: PlatformDashboardWorkshops(
        total: 3,
        active: 3,
        disabled: 0,
        createdInRange: 1,
        top: [],
      ),
      staff: PlatformDashboardStaff(admins: 2, technicians: 6, createdInRange: 1),
      jobs: PlatformDashboardJobs(
        total: 15,
        active: 6,
        pendingReview: 2,
        published: 7,
        publishedInRange: 7,
        byStatus: {'PUBLISHED': 7},
      ),
      config: PlatformDashboardConfig(
        templates: 3,
        templateVersions: 4,
        categories: 8,
        items: 50,
        languagesLive: 2,
        languagesTranslating: 0,
        languagesReview: 0,
        languagesDraft: 0,
      ),
      reports: PlatformDashboardReports(
        versions: 7,
        published: 7,
        documents: 7,
        readyDocuments: 7,
        failedDocuments: 0,
        exportBytes: 102400,
        activeLinks: 5,
        revokedLinks: 0,
      ),
      topTemplates: [
        PlatformTemplateUsage(
          templateId: 'tpl-1',
          name: 'Platform Standard',
          jobs: 10,
          published: 7,
        ),
      ],
      activity: [],
    );

    await pumpShot(
      tester,
      overrides: platformBaseOverrides(),
      messages: const <String, String>{
        'dashFlow': 'Flow',
        'dashboard.days': '{count} days',
        'dashboard.flow.created': 'Created',
        'dashboard.flow.published': 'Published',
        'dashQuality': 'Quality',
        'dashAvgScore': 'Avg score',
        'dashScoredSummary': '{scored} scored · {capped} safety-capped',
        'dashTurnaround': 'Turnaround',
        'dashNoData': 'No data',
        'dashTemplates': 'Top templates',
        'dashTemplateUsage': '{jobs} jobs · {published} published',
        'nav.checklist': 'Checklist',
      },
      child: Builder(
        builder: (context) {
          final strings = UiStrings.of(context);
          return Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  DashboardFlowCard(
                    strings: strings,
                    dashboard: dash,
                    days: 14,
                  ),
                  DashboardQualityCard(
                    strings: strings,
                    quality: dash.quality,
                  ),
                  DashboardTemplatesCard(
                    strings: strings,
                    topTemplates: dash.topTemplates,
                    onOpenTemplates: () {},
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    expect(find.text('Quality'), findsOneWidget);
    expect(find.text('87/100'), findsOneWidget);
    expect(find.text('Avg score'), findsOneWidget);
    expect(find.text('Top templates'), findsOneWidget);
    expect(find.text('Platform Standard'), findsOneWidget);
    expect(find.text('10 jobs · 7 published'), findsOneWidget);
  });
}
