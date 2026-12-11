import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/audit/audit_page.dart';
import 'package:platform_admin_app/src/platform_catalogue_models.dart';

import '../support/shot.dart';
import 'audit_test.dart';

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  testWidgets('audit_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_390.png');
  });

  testWidgets('audit_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_390_rtl.png');
  });

  testWidgets('audit_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_390_200.png');
  });

  testWidgets('audit_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_1024.png');
  });

  testWidgets('audit_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_1440.png');
  });

  testWidgets('audit_loading', (tester) async {
    final api = RecordingAuditApi(events: w8bEvents)
      ..pageCompleter = Completer<AuditEventPage>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8bTestMessages,
      overrides: w8bOverrides(api: api),
      child: const AuditLogPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_loading.png');
  });

  testWidgets('audit_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8bTestMessages,
      overrides: w8bOverrides(
        api: RecordingAuditApi(events: const <PlatformAuditEvent>[]),
      ),
      child: const AuditLogPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_empty.png');
  });

  testWidgets('audit_error', (tester) async {
    final api = RecordingAuditApi()..pageError = true;
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8bTestMessages,
      overrides: w8bOverrides(api: api),
      child: const AuditLogPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_error.png');
  });

  testWidgets('audit_filtered', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(initialAction: 'WORKSHOP_CREATED'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_filtered.png');
  });

  testWidgets('audit_detail_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(),
    );
    await tester.tap(find.byKey(const Key('audit-row-aud-1')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_detail_sheet.png');
  });

  testWidgets('audit_detail_sheet_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(),
    );
    await tester.tap(find.byKey(const Key('audit-row-aud-1')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_detail_sheet_390.png');
  });

  testWidgets('audit_filters_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(),
    );
    await tester.tap(find.byKey(const Key('audit-filters-button')));
    await _pumpFrames(tester);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_filters_sheet.png');
  });

  testWidgets('audit_export_menu', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8bTestMessages,
      overrides: w8bOverrides(),
      child: const AuditLogPage(),
    );
    await tester.tap(find.byKey(const Key('audit-export')));
    await _pumpFrames(tester);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_export_menu.png');
  });
}
