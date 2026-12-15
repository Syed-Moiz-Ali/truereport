import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/dashboard/dashboard_page.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_dashboard_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'dashboard_test.dart';

void main() {
  final overrides = platformBaseOverrides(
    messages: dashboardTestMessages,
    extra: [
      overviewProvider.overrideWith((ref) async => w2OverviewFixture),
      platformDashboardProvider.overrideWith(
        (ref, days) async => w2DashboardFixture,
      ),
    ],
  );

  testWidgets('dashboard_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides,
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_390.png');
  });

  testWidgets('dashboard_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides,
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_390_rtl.png');
  });

  testWidgets('dashboard_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides,
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_390_200.png');
  });

  testWidgets('dashboard_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: overrides,
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_768.png');
  });

  testWidgets('dashboard_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: overrides,
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_1024.png');
  });

  testWidgets('dashboard_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_1440.png');
  });

  testWidgets('dashboard_1440_full', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 1400),
      overrides: overrides,
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_1440_full.png');
  });

  // L2-01: bundled-ARB Arabic dashboard (real ar strings, not test maps).
  testWidgets('dashboard_1440_ar', (tester) async {
    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('ar'),
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        bundledStrings: true,
        bundledLocale: 'ar',
        extra: [
          overviewProvider.overrideWith((ref) async => w2OverviewFixture),
          platformDashboardProvider.overrideWith(
            (ref, days) async => w2DashboardFixture,
          ),
        ],
      ),
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_1440_ar.png');
  });

  testWidgets('dashboard_loading', (tester) async {
    final pendingOverview = Completer<OverviewSummary>();
    final pendingDash = Completer<PlatformDashboard>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: dashboardTestMessages,
        extra: [
          overviewProvider.overrideWith((ref) => pendingOverview.future),
          platformDashboardProvider.overrideWith(
            (ref, days) => pendingDash.future,
          ),
        ],
      ),
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_loading.png');
  });

  testWidgets('dashboard_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: dashboardTestMessages,
        extra: [
          overviewProvider.overrideWith((ref) async => throw StateError('err')),
          platformDashboardProvider.overrideWith(
            (ref, days) async => w2DashboardFixture,
          ),
        ],
      ),
      messages: dashboardTestMessages,
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_error.png');
  });

  testWidgets('dashboard_empty', (tester) async {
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
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/dashboard_empty.png');
  });
}
