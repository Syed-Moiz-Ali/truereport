import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/workshops/workshop_form.dart';
import 'package:platform_admin_app/src/features/workshops/workshops_screen.dart';
import 'package:platform_admin_app/src/platform_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'workshops_test.dart';

void main() {
  final overrides = platformBaseOverrides(
    messages: workshopsTestMessages,
    extra: [
      hierarchyStateProvider.overrideWith((ref) async => w3aHierarchyFixture),
      timezonesProvider.overrideWith((ref) async => fixtureTimezones),
    ],
  );

  testWidgets('workshops_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_390.png');
  });

  testWidgets('workshops_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_390_rtl.png');
  });

  testWidgets('workshops_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_390_200.png');
  });

  testWidgets('workshops_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_768.png');
  });

  testWidgets('workshops_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_1024.png');
  });

  testWidgets('workshops_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_1440.png');
  });

  testWidgets('workshops_grid_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(initialView: 'grid'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_grid_1440.png');
  });

  testWidgets('workshops_loading', (tester) async {
    final completer = Completer<HierarchyResponse>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: workshopsTestMessages,
        extra: [
          hierarchyStateProvider.overrideWith((ref) => completer.future),
        ],
      ),
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_loading.png');
  });

  testWidgets('workshops_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: workshopsTestMessages,
        extra: [
          hierarchyStateProvider.overrideWith(
            (ref) async => const HierarchyResponse(
              workshops: <HierarchyWorkshop>[],
              totalWorkshops: 0,
              totalAccounts: 0,
            ),
          ),
        ],
      ),
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_empty.png');
  });

  testWidgets('workshops_no_results', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(initialQuery: 'nonexistent'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_no_results.png');
  });

  testWidgets('workshops_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: workshopsTestMessages,
        extra: [
          hierarchyStateProvider.overrideWith(
            (ref) async => throw StateError('net'),
          ),
        ],
      ),
      messages: workshopsTestMessages,
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshops_error.png');
  });

  testWidgets('workshop_new_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopFormPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_new_390.png');
  });

  testWidgets('workshop_new_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopFormPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_new_1440.png');
  });

  testWidgets('workshop_edit_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: workshopsTestMessages,
      child: const WorkshopFormPage(workshopId: 'ws-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_edit_1440.png');
  });
}
