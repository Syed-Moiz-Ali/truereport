import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/documents/document_types_page.dart';
import 'package:platform_admin_app/src/features/governance/config_health_page.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'w6_test.dart';

void main() {
  List<Override> docOverrides({
    List<ReportDocumentType>? items,
    Object? error,
    bool neverComplete = false,
  }) => platformBaseOverrides(
    messages: w6TestMessages,
    extra: [
      documentTypesProvider.overrideWith((_) {
        if (neverComplete) return Completer<List<ReportDocumentType>>().future;
        if (error != null) return Future.error(error);
        return Future.value(items ?? w6DocumentTypesFixture);
      }),
    ],
  );

  List<Override> healthOverrides({ConfigHealth? health, Object? error}) =>
      platformBaseOverrides(
        messages: w6TestMessages,
        extra: [
          configHealthProvider.overrideWith((_) {
            if (error != null) return Future.error(error);
            return Future.value(health ?? w6UnhealthyFixture);
          }),
        ],
      );

  testWidgets('document_types_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: docOverrides(),
      messages: w6TestMessages,
      child: const DocumentTypesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/document_types_390.png');
  });

  testWidgets('document_types_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: docOverrides(),
      messages: w6TestMessages,
      child: const DocumentTypesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/document_types_390_rtl.png');
  });

  testWidgets('document_types_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: docOverrides(),
      messages: w6TestMessages,
      child: const DocumentTypesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/document_types_390_200.png');
  });

  testWidgets('document_types_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      overrides: docOverrides(),
      messages: w6TestMessages,
      child: const DocumentTypesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/document_types_1024.png');
  });

  testWidgets('document_types_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: docOverrides(),
      messages: w6TestMessages,
      child: const DocumentTypesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/document_types_1440.png');
  });

  testWidgets('document_types_loading', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: docOverrides(neverComplete: true),
      messages: w6TestMessages,
      child: const DocumentTypesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/document_types_loading.png');
  });

  testWidgets('document_types_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: docOverrides(items: const []),
      messages: w6TestMessages,
      child: const DocumentTypesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/document_types_empty.png');
  });

  testWidgets('document_types_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: docOverrides(
        error: const AppFailure(
          statusCode: 500,
          code: 'ERR',
          messageKey: 'err',
        ),
      ),
      messages: w6TestMessages,
      child: const DocumentTypesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/document_types_error.png');
  });

  testWidgets('document_type_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: docOverrides(),
      messages: w6TestMessages,
      child: const DocumentTypesPage(),
    );
    await tester.tap(
      find.byKey(const Key('document-type-edit-VEHICLE_REGISTRATION')),
    );
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/document_type_sheet.png');
  });

  testWidgets('config_health_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: healthOverrides(),
      messages: w6TestMessages,
      child: const ConfigHealthPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/config_health_390.png');
  });

  testWidgets('config_health_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: healthOverrides(),
      messages: w6TestMessages,
      child: const ConfigHealthPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/config_health_390_rtl.png');
  });

  testWidgets('config_health_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: healthOverrides(),
      messages: w6TestMessages,
      child: const ConfigHealthPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/config_health_390_200.png');
  });

  testWidgets('config_health_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: healthOverrides(),
      messages: w6TestMessages,
      child: const ConfigHealthPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/config_health_1440.png');
  });

  testWidgets('config_health_healthy', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: healthOverrides(health: w6HealthyFixture),
      messages: w6TestMessages,
      child: const ConfigHealthPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/config_health_healthy.png');
  });

  testWidgets('config_health_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: healthOverrides(
        error: const AppFailure(
          statusCode: 500,
          code: 'ERR',
          messageKey: 'err',
        ),
      ),
      messages: w6TestMessages,
      child: const ConfigHealthPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/config_health_error.png');
  });

  testWidgets('config_health_filtered', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: healthOverrides(),
      messages: w6TestMessages,
      child: const ConfigHealthPage(initialEntity: 'ITEM'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/config_health_filtered.png');
  });
}
