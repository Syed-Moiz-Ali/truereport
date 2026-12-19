import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/master_library/item_create_page.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'checklist_test.dart';
import 'item_create_test.dart';

void main() {
  final overrides = platformBaseOverrides(
    messages: itemCreateTestMessages,
    extra: [
      categoriesProvider.overrideWith((ref) async => w4aCategoriesFixture),
      optionSetsProvider.overrideWith((ref) async => w4c1UnitOptionSetsFixture),
      equipmentProvider.overrideWith((ref) async => w4c1EquipmentFixture),
    ],
  );

  testWidgets('item_new_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_390.png');
  });

  testWidgets('item_new_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_390_rtl.png');
  });

  testWidgets('item_new_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_390_200.png');
  });

  testWidgets('item_new_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_768.png');
  });

  testWidgets('item_new_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_1024.png');
  });

  testWidgets('item_new_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_1440.png');
  });

  testWidgets('item_new_validation', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    final publish = find.byKey(const Key('item-create-publish'));
    await tester.ensureVisible(publish);
    await tester.pumpAndSettle();
    await tester.tap(publish);
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_validation.png');
  });

  testWidgets('item_new_preset_measurement_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    await tester.tap(find.byKey(const Key('item-new-preset-measurement')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('item-new-unit')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_preset_measurement_1440.png');
  });

  testWidgets('item_new_preset_visual_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    await tester.tap(find.byKey(const Key('item-new-preset-visual')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_preset_visual_390_rtl.png');
  });

  testWidgets('item_new_preset_functional_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(),
    );
    await tester.tap(find.byKey(const Key('item-new-preset-functional')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_preset_functional_1440.png');
  });

  testWidgets('item_new_advanced_open', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: itemCreateTestMessages,
      child: const ItemCreatePage(initialAdvancedOpen: true),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_new_advanced_open.png');
  });
}
