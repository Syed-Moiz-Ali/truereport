/// M3-07 platform billing console goldens: directory and record at desktop
/// and phone, with Arabic RTL shots that are reviewed for direction, wrapping
/// and LTR-pinned money. Real fonts, DPR 1.0 (repo golden policy).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/billing/billing_console_page.dart';
import 'package:platform_admin_app/src/features/billing/billing_record_page.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    required Size size,
    Locale locale = const Locale('en'),
  }) {
    return pumpShot(
      tester,
      size: size,
      locale: locale,
      overrides: platformScreenOverrides(),
      child: child,
    );
  }

  testWidgets('billing_console_1440', (tester) async {
    await pump(tester, const BillingConsolePage(), size: const Size(1440, 900));
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/billing_console_1440.png');
  });

  testWidgets('billing_console_390', (tester) async {
    await pump(tester, const BillingConsolePage(), size: const Size(390, 844));
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/billing_console_390.png');
  });

  testWidgets('billing_console_390_rtl', (tester) async {
    await pump(
      tester,
      const BillingConsolePage(),
      size: const Size(390, 844),
      locale: const Locale('ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/billing_console_390_rtl.png');
  });

  testWidgets('billing_record_1440', (tester) async {
    await pump(
      tester,
      BillingRecordPage(organisationId: 'org-1', onDownload: (_, _) {}),
      size: const Size(1440, 900),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/billing_record_1440.png');
  });

  testWidgets('billing_record_390', (tester) async {
    await pump(
      tester,
      BillingRecordPage(organisationId: 'org-1', onDownload: (_, _) {}),
      size: const Size(390, 844),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/billing_record_390.png');
  });

  testWidgets('billing_record_390_rtl', (tester) async {
    await pump(
      tester,
      BillingRecordPage(organisationId: 'org-1', onDownload: (_, _) {}),
      size: const Size(390, 844),
      locale: const Locale('ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/billing_record_390_rtl.png');
  });
}
