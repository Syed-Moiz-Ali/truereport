import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/audit/audit_page.dart';
import 'package:platform_admin_app/src/platform_catalogue_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'audit_test.dart';

/// Production bundle for [code], loaded so the per-language shots render
/// the shipped strings (missing keys fall back to the seeded English
/// remote bundle).
Map<String, String> _loadBundle(String code) {
  Map<String, dynamic> load(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  // Production merge order: common bundle under platform-admin bundle.
  final merged = <String, dynamic>{
    ...load('../../../server/src/main/resources/i18n/common/$code.json'),
    ...load(
      '../../../server/src/main/resources/i18n/platform_admin/$code.json',
    ),
  };
  return merged.map((key, value) => MapEntry(key, value as String));
}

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

  testWidgets('audit_1440_es', (tester) async {
    final spanish = _loadBundle('es');
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      locale: const Locale('es'),
      messages: spanish,
      overrides: platformBaseOverrides(
        messages: spanish,
        extra: [
          platformConfigApiProvider.overrideWithValue(RecordingAuditApi()),
        ],
      ),
      child: const AuditLogPage(),
    );
    // A Spanish session renders shipped Spanish labels (W10 backlog guard).
    expect(find.textContaining('Desde la fecha'), findsOneWidget);
    // W11.1: the Reason column header comes from the common bundle.
    expect(find.text('Reason'), findsNothing);
    expect(find.text('Razón'), findsWidgets);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_1440_es.png');
  });

  testWidgets('audit_1440_fr', (tester) async {
    final french = _loadBundle('fr');
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      locale: const Locale('fr'),
      messages: french,
      overrides: platformBaseOverrides(
        messages: french,
        extra: [
          platformConfigApiProvider.overrideWithValue(RecordingAuditApi()),
        ],
      ),
      child: const AuditLogPage(),
    );
    // A French session renders shipped French labels (W11 guard shot).
    expect(find.text('À partir de la date'), findsOneWidget);
    expect(find.text('Exporter'), findsOneWidget);
    expect(find.text('Toute date'), findsWidgets);
    expect(find.textContaining('événements'), findsWidgets);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_1440_fr.png');
  });

  testWidgets('audit_1440_ar', (tester) async {
    final arabic = _loadBundle('ar');
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      locale: const Locale('ar'),
      messages: arabic,
      overrides: platformBaseOverrides(
        messages: arabic,
        extra: [
          platformConfigApiProvider.overrideWithValue(RecordingAuditApi()),
        ],
      ),
      child: const AuditLogPage(),
    );
    // An Arabic (RTL) session renders shipped Arabic labels (W11 guard).
    expect(find.text('تصدير'), findsOneWidget);
    expect(find.text('أي تاريخ'), findsWidgets);
    expect(find.textContaining('أحداث'), findsWidgets);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/audit_1440_ar.png');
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
