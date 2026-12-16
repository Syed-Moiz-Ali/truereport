import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/dashboard/dashboard_page.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_dashboard_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/live_region_probe.dart';
import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> dashboardTestMessages = <String, String>{
  ...platformShellMessages,
  'dashControlRoom': 'Control Room',
  'dashUpdated': 'Updated {time}',
  'dashWatchlist': 'Watchlist',
  'dashFlow': 'Flow',
  'dashWorkshops': 'Workshops',
  'dashStaff': 'Staff',
  'dashJobs': 'Quality',
  'dashConfig': 'Configuration',
  'dashReports': 'Reports',
  'dashTemplates': 'Top templates',
  'dashActivity': 'Recent activity',
  'dashNoData': 'No data',
  'dashRange7d': '7D',
  'dashRange14d': '14D',
  'dashRange30d': '30D',
  'dashChecklistIssues': 'Checklist issues',
  'dashQuality': 'Quality',
  'dashTurnaround': 'Turnaround',
  'dashJustNow': 'just now',
  'dashMinutesAgo': '{count} min ago',
  'dashHoursAgo': '{count} hr ago',
  'dashDaysAgo': '{count} days ago',
  'dashJobsInRange': '{count} jobs in range',
  'dashScoredSummary': '{scored} scored · {capped} safety-capped',
  'dashActiveOfTotal': '{active} of {total} active',
  'dashTotalCount': '{count} total',
  'dashLiveOfTotal': '{live} live of {total}',
  'dashOther': 'Other',
  'dashAvgScore': 'Avg score',
  'dashAdmins': 'Admins',
  'dashCreatedInRange': 'Created in range',
  'dashTemplateUsage': '{jobs} jobs · {published} published',
  'dashReadyOfTotal': '{ready} of {total} ready',
  'page.dashboard.subtitle': 'Platform overview and recent activity',
  'dashboard.days': '{count} days',
  'dashActiveWorkshops': 'Active workshops',
  'dashActiveJobs': 'Active jobs',
  'dashPendingReviews': 'Pending reviews',
  'dashPublishedReports': 'Published reports',
  'dashLanguagesLive': 'Languages live',
  'dashChecklistHealth': 'Checklist health',
  'dashboard.alert.checklist.action': 'Review checklist health',
  'dashboard.flow.created': 'Created',
  'dashboard.flow.published': 'Published',
  'dashboard.flow.empty': 'No job activity in this range',
  'dashboard.status.title': 'Jobs by status',
  'dashboard.config.templates': 'Templates',
  'dashboard.config.versions': 'Published versions',
  'dashboard.config.categories': 'Categories',
  'dashboard.config.items': 'Published items',
  'dashboard.languages.live': 'Live',
  'dashboard.languages.translating': 'Translating',
  'dashboard.languages.review': 'In review',
  'dashboard.languages.draft': 'Draft',
  'dashboard.reports.versions': 'Report versions',
  'dashboard.reports.documentsReady': 'Documents ready',
  'dashboard.reports.documentsFailed': 'Documents failed',
  'dashboard.reports.exports': 'Exports',
  'dashboard.reports.activeLinks': 'Active links',
  'dashboard.reports.revokedLinks': 'Revoked links',
  'dashboard.insights.error': 'Could not load dashboard insights.',
  'dashboard.insights.retry': 'Retry',
  'button.audit.viewAll': 'View all',
  'empty.activity.title': 'No recent activity',
  'empty.workshops.title': 'No workshops yet',
  'empty.workshops.body': 'Add your first workshop to get started.',
  'page.workshops.add': 'Add workshop',
  'page.health.title': 'Config health',
  'dashTechnicians': 'Technicians',
  'role.workshopAdmin': 'Workshop Admin',
  'overview.kpi.workshops': 'Active workshops',
  'overview.kpi.jobs': 'Active jobs',
  'overview.alert.failedDocs.title': '3 failed report exports',
  'overview.alert.failedDocs.body': 'Review document types.',
  'overview.alert.failedDocs.action': 'Open reports',
};

// Relative to now so goldens never drift.
final PlatformDashboard w2DashboardFixture = PlatformDashboard.fromJson(
  <String, dynamic>{
    'days': 14,
    'generatedAt': DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 8))
        .toIso8601String(),
    'today': <String, dynamic>{
      'date': '2026-12-09',
      'created': 9,
      'published': 7,
    },
    'previousCreated': 64,
    'previousPublished': 58,
    'trend': <Map<String, dynamic>>[
      for (var d = 1; d <= 14; d++)
        <String, dynamic>{
          'date': '2026-12-${d.toString().padLeft(2, '0')}',
          'created': 5 + (d % 4),
          'published': 4 + (d % 4),
        },
    ],
    'turnaround': <String, dynamic>{'averageMinutes': 132, 'sampleSize': 61},
    'quality': <String, dynamic>{
      'averageScore': 84,
      'scoredJobs': 61,
      'safetyCappedJobs': 3,
      'grades': <Map<String, dynamic>>[
        <String, dynamic>{'grade': 'A', 'count': 28},
        <String, dynamic>{'grade': 'B', 'count': 21},
        <String, dynamic>{'grade': 'C', 'count': 9},
        <String, dynamic>{'grade': 'D', 'count': 3},
      ],
    },
    'workshops': <String, dynamic>{
      'total': 12,
      'active': 9,
      'disabled': 3,
      'createdInRange': 2,
      'top': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'ws-1', 'name': 'Al Rashid Motors', 'jobs': 34},
        <String, dynamic>{'id': 'ws-2', 'name': 'Gulf Star Auto', 'jobs': 22},
      ],
    },
    'staff': <String, dynamic>{
      'admins': 4,
      'technicians': 38,
      'createdInRange': 5,
    },
    'jobs': <String, dynamic>{
      'total': 145,
      'active': 41,
      'pendingReview': 7,
      'published': 97,
      'publishedInRange': 68,
      'byStatus': <String, dynamic>{
        'PUBLISHED': 97,
        'IN_PROGRESS': 26,
        'PENDING_REVIEW': 7,
      },
    },
    'config': <String, dynamic>{
      'templates': 6,
      'templateVersions': 11,
      'categories': 14,
      'items': 218,
      'languagesLive': 4,
      'languagesTranslating': 1,
      'languagesReview': 1,
      'languagesDraft': 0,
    },
    'reports': <String, dynamic>{
      'versions': 97,
      'published': 97,
      'documents': 97,
      'readyDocuments': 94,
      'failedDocuments': 3,
      'exportBytes': 2457600,
      'activeLinks': 72,
      'revokedLinks': 4,
    },
    'topTemplates': <Map<String, dynamic>>[
      <String, dynamic>{
        'templateId': 'tpl-1',
        'name': '50-Point Pre-Purchase',
        'jobs': 54,
        'published': 48,
      },
      <String, dynamic>{
        'templateId': 'tpl-2',
        'name': 'Annual Safety Check',
        'jobs': 31,
        'published': 27,
      },
      <String, dynamic>{
        'templateId': 'tpl-3',
        'name': 'EV Battery & Drivetrain',
        'jobs': 19,
        'published': 16,
      },
    ],
    'activity': <Map<String, dynamic>>[
      <String, dynamic>{
        // Relative to now so goldens never drift.
        'at': DateTime.now()
            .toUtc()
            .subtract(const Duration(days: 8, hours: 1))
            .toIso8601String(),
        'actor': 'Amina Al Mansoor',
        'action': 'WORKSHOP_CREATED',
        'entityType': 'WORKSHOP',
        'entityId': 'ws-1',
      },
    ],
  },
);

final OverviewSummary w2OverviewFixture = OverviewSummary.fromJson(
  const <String, dynamic>{
    'workshops': <String, dynamic>{'total': 12, 'active': 9},
    'staff': <String, dynamic>{'technicians': 38, 'admins': 4},
    'jobs': <String, dynamic>{'active': 41, 'pendingReview': 7},
    'reports': <String, dynamic>{'published': 97},
    'checklist': <String, dynamic>{
      'categories': 14,
      'items': 218,
      'templates': 6,
      'healthy': false,
      'issues': 2,
    },
    'languages': <String, dynamic>{'live': 4, 'translating': 1},
    'metricCards': <Map<String, dynamic>>[
      <String, dynamic>{
        'code': 'ACTIVE_WORKSHOPS',
        'labelKey': 'overview.kpi.workshops',
        'value': '9',
        'tone': 'success',
        'order': 1,
      },
      <String, dynamic>{
        'code': 'ACTIVE_JOBS',
        'labelKey': 'overview.kpi.jobs',
        'value': '41',
        'tone': 'info',
        'order': 2,
      },
    ],
    'localizedAlerts': <Map<String, dynamic>>[
      <String, dynamic>{
        'code': 'FAILED_DOCUMENTS',
        'severity': 'WARNING',
        'order': 1,
        'titleKey': 'overview.alert.failedDocs.title',
        'bodyKey': 'overview.alert.failedDocs.body',
        'args': <String, dynamic>{'count': '3'},
        'action': <String, dynamic>{
          'labelKey': 'overview.alert.failedDocs.action',
          'route': '/reports/document-types',
        },
      },
    ],
  },
);

void main() {
  testWidgets('renders all modules with real numbers and switches range', (
    tester,
  ) async {
    final requestedDays = <int>[];
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: dashboardTestMessages,
        extra: [
          overviewProvider.overrideWith((ref) async => w2OverviewFixture),
          platformDashboardProvider.overrideWith((ref, days) async {
            requestedDays.add(days);
            return w2DashboardFixture;
          }),
        ],
      ),
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );

    expect(requestedDays, [14]);
    expect(find.text('Control Room'), findsOneWidget);
    expect(find.text('84/100'), findsOneWidget);
    expect(find.text('Avg score'), findsOneWidget);
    expect(find.text('94 of 97 ready'), findsOneWidget);
    expect(find.text('54 jobs · 48 published'), findsOneWidget);
    expect(find.text('Al Rashid Motors'), findsOneWidget);
    expect(find.text('50-Point Pre-Purchase'), findsOneWidget);
    expect(find.text('3 failed report exports'), findsOneWidget);
    expect(find.byKey(const Key('dash-hero-grid-3x2')), findsNothing);
    expect(find.byKey(const Key('dash-jobs-stacked-bar')), findsOneWidget);

    await tester.tap(find.text('7D'));
    await tester.pumpAndSettle();
    expect(requestedDays, [14, 7]);

    await tester.tap(find.text('30D'));
    await tester.pumpAndSettle();
    expect(requestedDays, [14, 7, 30]);
  });

  testWidgets(
    'watchlist action and workshop leader route to served destinations',
    (tester) async {
      final navigated = <String>[];
      final router = GoRouter(
        initialLocation: '/dashboard',
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, _) => inShell('/dashboard', const DashboardPage()),
          ),
          GoRoute(
            path: '/reports/document-types',
            builder: (_, state) {
              navigated.add(state.uri.path);
              return const Scaffold(body: Text('reports-dest'));
            },
          ),
          GoRoute(
            path: '/workshops/:id',
            builder: (_, state) {
              navigated.add(state.uri.path);
              return const Scaffold(body: Text('workshop-dest'));
            },
          ),
        ],
      );

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: platformBaseOverrides(
            messages: dashboardTestMessages,
            extra: [
              overviewProvider.overrideWith((ref) async => w2OverviewFixture),
              platformDashboardProvider.overrideWith(
                (ref, days) async => w2DashboardFixture,
              ),
            ],
          ),
          child: UiStringsScope(
            strings: UiStrings.fromRemoteEnglish(dashboardTestMessages),
            child: MaterialApp.router(
              theme: platformTheme(),
              routerConfig: router,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('dash-alert-action-FAILED_DOCUMENTS')),
      );
      await tester.pumpAndSettle();
      expect(navigated, ['/reports/document-types']);

      router.go('/dashboard');
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('dash-workshop-leader-ws-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dash-workshop-leader-ws-1')));
      await tester.pumpAndSettle();
      expect(navigated, ['/reports/document-types', '/workshops/ws-1']);
    },
  );

  testWidgets(
    'empty, error, and fallback metricCards states work without zero fabrication',
    (tester) async {
      // Empty workspace state
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        overrides: platformBaseOverrides(
          messages: dashboardTestMessages,
          extra: [
            overviewProvider.overrideWith((ref) async => OverviewSummary.empty),
            platformDashboardProvider.overrideWith(
              (ref, days) async => w2DashboardFixture,
            ),
          ],
        ),
        messages: dashboardTestMessages,
        child: const DashboardPage(),
      );
      expect(find.byKey(const Key('dash-empty-card')), findsOneWidget);
      expect(find.byKey(const Key('dash-empty-add-workshop')), findsOneWidget);

      // Overview error state
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        overrides: platformBaseOverrides(
          messages: dashboardTestMessages,
          extra: [
            overviewProvider.overrideWith(
              (ref) async => throw StateError('net'),
            ),
            platformDashboardProvider.overrideWith(
              (ref, days) async => w2DashboardFixture,
            ),
          ],
        ),
        messages: dashboardTestMessages,
        child: const DashboardPage(),
      );
      expect(find.byKey(const Key('dash-error-card')), findsOneWidget);

      // Dashboard insights failure falls back to summary.metricCards (9, 41)
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        overrides: platformBaseOverrides(
          messages: dashboardTestMessages,
          extra: [
            overviewProvider.overrideWith((ref) async => w2OverviewFixture),
            platformDashboardProvider.overrideWith(
              (ref, days) async => throw StateError('insights down'),
            ),
          ],
        ),
        messages: dashboardTestMessages,
        child: const DashboardPage(),
      );
      expect(find.byKey(const Key('dash-kpi-ribbon')), findsOneWidget);
      expect(find.byKey(const Key('dash-insights-error')), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('41'), findsOneWidget);
    },
  );

  testWidgets(
    'phone stacks modules in exact order and handles RTL and 200% scale',
    (tester) async {
      await pumpShot(
        tester,
        size: const Size(390, 844),
        overrides: platformBaseOverrides(
          messages: dashboardTestMessages,
          extra: [
            overviewProvider.overrideWith((ref) async => w2OverviewFixture),
            platformDashboardProvider.overrideWith(
              (ref, days) async => w2DashboardFixture,
            ),
          ],
        ),
        messages: dashboardTestMessages,
        child: const DashboardPage(),
      );

      expect(find.byKey(const Key('dash-hero-grid-3x2')), findsOneWidget);

      const keys = <String>[
        'dash-kpi-ribbon',
        'dash-watchlist-card',
        'dash-flow-card',
        'dash-quality-card',
        'dash-workshops-card',
        'dash-jobs-card',
        'dash-config-card',
        'dash-reports-card',
        'dash-templates-card',
        'dash-staff-card',
        'dash-activity-card',
      ];
      var prevTop = -1.0;
      for (final k in keys) {
        final top = tester.getTopLeft(find.byKey(Key(k))).dy;
        expect(
          top,
          greaterThan(prevTop),
          reason: '$k should appear below previous',
        );
        prevTop = top;
      }

      // RTL + 200% scale
      await pumpShot(
        tester,
        size: const Size(390, 844),
        locale: const Locale('ar'),
        textScale: 2.0,
        overrides: platformBaseOverrides(
          messages: dashboardTestMessages,
          extra: [
            overviewProvider.overrideWith((ref) async => w2OverviewFixture),
            platformDashboardProvider.overrideWith(
              (ref, days) async => w2DashboardFixture,
            ),
          ],
        ),
        messages: dashboardTestMessages,
        child: const DashboardPage(),
      );
      expect(tester.takeException(), isNull);
    },
  );

  test('dashboard sections use no PtPalette.info (green-only palette)', () {
    final sections = File('lib/src/features/dashboard/dashboard_sections.dart')
        .readAsStringSync();
    final page = File('lib/src/features/dashboard/dashboard_page.dart')
        .readAsStringSync();
    expect(sections.contains('PtPalette.info'), isFalse);
    expect(page.contains('PtPalette.info'), isFalse);
  });

  testWidgets(
    'jobs stacked bar sums to total and omits Other when byStatus is complete',
    (tester) async {
      final completeDashboard = PlatformDashboard.fromJson(<String, dynamic>{
        ...w2DashboardFixtureJson(),
        'jobs': <String, dynamic>{
          'total': 145,
          'active': 41,
          'pendingReview': 7,
          'published': 97,
          'publishedInRange': 68,
          'byStatus': <String, dynamic>{
            'PUBLISHED': 97,
            'IN_PROGRESS': 26,
            'PENDING_REVIEW': 7,
            'CREATED': 15,
          },
        },
      });

      await pumpShot(
        tester,
        size: const Size(1440, 900),
        overrides: platformBaseOverrides(
          messages: dashboardTestMessages,
          extra: [
            overviewProvider.overrideWith((ref) async => w2OverviewFixture),
            platformDashboardProvider.overrideWith(
              (ref, days) async => completeDashboard,
            ),
          ],
        ),
        messages: dashboardTestMessages,
        child: const DashboardPage(),
      );

      final bar = find.byKey(const Key('dash-jobs-stacked-bar'));
      final segments = tester
          .widgetList<Expanded>(
            find.descendant(of: bar, matching: find.byType(Expanded)),
          )
          .toList();
      final flexSum = segments.fold<int>(0, (acc, e) => acc + e.flex);
      expect(flexSum, 145);
      expect(find.byKey(const Key('dash-jobs-segment-OTHER')), findsNothing);
      expect(find.byKey(const Key('dash-jobs-row-OTHER')), findsNothing);
      expect(find.byKey(const Key('dash-jobs-row-CREATED')), findsOneWidget);

      // Incomplete byStatus adds Other segment so stacked bar still sums to 145.
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        overrides: platformBaseOverrides(
          messages: dashboardTestMessages,
          extra: [
            overviewProvider.overrideWith((ref) async => w2OverviewFixture),
            platformDashboardProvider.overrideWith(
              (ref, days) async => w2DashboardFixture,
            ),
          ],
        ),
        messages: dashboardTestMessages,
        child: const DashboardPage(),
      );

      final incompleteSegments = tester
          .widgetList<Expanded>(
            find.descendant(of: bar, matching: find.byType(Expanded)),
          )
          .toList();
      final incompleteFlexSum = incompleteSegments.fold<int>(
        0,
        (acc, e) => acc + e.flex,
      );
      expect(incompleteFlexSum, 145);
      expect(find.byKey(const Key('dash-jobs-segment-OTHER')), findsOneWidget);
      expect(find.byKey(const Key('dash-jobs-row-OTHER')), findsOneWidget);
    },
  );

  testWidgets(
    'KPI ribbon counters are live regions and announce range changes',
    (tester) async {
      final handle = tester.ensureSemantics();
      final sevenDayDashboard = PlatformDashboard.fromJson(<String, dynamic>{
        ...w2DashboardFixtureJson(),
        'workshops': <String, dynamic>{
          ...w2DashboardFixtureJson()['workshops'] as Map<String, dynamic>,
          'active': 10,
        },
      });

      await pumpShot(
        tester,
        size: const Size(1440, 900),
        overrides: platformBaseOverrides(
          messages: dashboardTestMessages,
          extra: [
            overviewProvider.overrideWith((ref) async => w2OverviewFixture),
            platformDashboardProvider.overrideWith(
              (ref, days) async =>
                  days == 7 ? sevenDayDashboard : w2DashboardFixture,
            ),
          ],
        ),
        messages: dashboardTestMessages,
        child: const DashboardPage(),
      );
      final probe = LiveRegionProbe(tester)..start();

      for (final label in <String>[
        'Active workshops: 9',
        'Active jobs: 41',
        'Pending reviews: 7',
        'Published reports: 97',
        'Languages live: 4',
        'Checklist issues: 2',
      ]) {
        expectLiveRegion(tester, find.bySemanticsLabel(label), label);
      }

      await tester.tap(find.text('7D'));
      await tester.pumpAndSettle();

      // Only the workshops KPI moved, so exactly one announcement.
      expect(probe.take(), <String>['Active workshops: 10']);
      handle.dispose();
    },
  );
}

Map<String, dynamic> w2DashboardFixtureJson() => <String, dynamic>{
  'days': 14,
  'generatedAt': '2026-12-01T06:00:00Z',
  'today': <String, dynamic>{
    'date': '2026-12-09',
    'created': 9,
    'published': 7,
  },
  'previousCreated': 64,
  'previousPublished': 58,
  'trend': w2DashboardFixture.trend
      .map(
        (t) => <String, dynamic>{
          'date': t.date,
          'created': t.created,
          'published': t.published,
        },
      )
      .toList(),
  'turnaround': <String, dynamic>{
    'averageMinutes': w2DashboardFixture.turnaround.averageMinutes,
    'sampleSize': w2DashboardFixture.turnaround.sampleSize,
  },
  'quality': <String, dynamic>{
    'averageScore': w2DashboardFixture.quality.averageScore,
    'scoredJobs': w2DashboardFixture.quality.scoredJobs,
    'safetyCappedJobs': w2DashboardFixture.quality.safetyCappedJobs,
    'grades': w2DashboardFixture.quality.grades
        .map((g) => <String, dynamic>{'grade': g.grade, 'count': g.count})
        .toList(),
  },
  'workshops': <String, dynamic>{
    'total': w2DashboardFixture.workshops.total,
    'active': w2DashboardFixture.workshops.active,
    'disabled': w2DashboardFixture.workshops.disabled,
    'createdInRange': w2DashboardFixture.workshops.createdInRange,
    'top': w2DashboardFixture.workshops.top
        .map(
          (w) => <String, dynamic>{'id': w.id, 'name': w.name, 'jobs': w.jobs},
        )
        .toList(),
  },
  'staff': <String, dynamic>{
    'admins': w2DashboardFixture.staff.admins,
    'technicians': w2DashboardFixture.staff.technicians,
    'createdInRange': w2DashboardFixture.staff.createdInRange,
  },
  'jobs': <String, dynamic>{
    'total': w2DashboardFixture.jobs.total,
    'active': w2DashboardFixture.jobs.active,
    'pendingReview': w2DashboardFixture.jobs.pendingReview,
    'published': w2DashboardFixture.jobs.published,
    'publishedInRange': w2DashboardFixture.jobs.publishedInRange,
    'byStatus': w2DashboardFixture.jobs.byStatus,
  },
  'config': <String, dynamic>{
    'templates': w2DashboardFixture.config.templates,
    'templateVersions': w2DashboardFixture.config.templateVersions,
    'categories': w2DashboardFixture.config.categories,
    'items': w2DashboardFixture.config.items,
    'languagesLive': w2DashboardFixture.config.languagesLive,
    'languagesTranslating': w2DashboardFixture.config.languagesTranslating,
    'languagesReview': w2DashboardFixture.config.languagesReview,
    'languagesDraft': w2DashboardFixture.config.languagesDraft,
  },
  'reports': <String, dynamic>{
    'versions': w2DashboardFixture.reports.versions,
    'published': w2DashboardFixture.reports.published,
    'documents': w2DashboardFixture.reports.documents,
    'readyDocuments': w2DashboardFixture.reports.readyDocuments,
    'failedDocuments': w2DashboardFixture.reports.failedDocuments,
    'exportBytes': w2DashboardFixture.reports.exportBytes,
    'activeLinks': w2DashboardFixture.reports.activeLinks,
    'revokedLinks': w2DashboardFixture.reports.revokedLinks,
  },
  'topTemplates': w2DashboardFixture.topTemplates
      .map(
        (t) => <String, dynamic>{
          'templateId': t.templateId,
          'name': t.name,
          'jobs': t.jobs,
          'published': t.published,
        },
      )
      .toList(),
  'activity': const <dynamic>[],
};
