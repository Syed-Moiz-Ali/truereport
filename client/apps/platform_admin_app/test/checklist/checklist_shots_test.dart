import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/master_library/categories_screen.dart';
import 'package:platform_admin_app/src/features/master_library/master_library_screen.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'checklist_test.dart';

void main() {
  final overrides = platformBaseOverrides(
    messages: checklistTestMessages,
    extra: [
      categoriesProvider.overrideWith((ref) async => w4aCategoriesFixture),
      itemsProvider.overrideWith((ref, query) async {
        return w4aItemsFixture.where((item) {
          if (query.categoryId.isNotEmpty &&
              item.categoryId != query.categoryId) {
            return false;
          }
          if (query.status.isNotEmpty &&
              item.status.toUpperCase() != query.status) {
            return false;
          }
          if (query.search.isNotEmpty) {
            final q = query.search.toLowerCase();
            return item.label.toLowerCase().contains(q) ||
                item.code.toLowerCase().contains(q);
          }
          return true;
        }).toList(growable: false);
      }),
      configHealthProvider.overrideWith((ref) async => w4aHealthIssuesFixture),
    ],
  );

  testWidgets('checklist_items_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_390.png');
  });

  testWidgets('checklist_items_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_390_rtl.png');
  });

  testWidgets('checklist_items_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides,
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_390_200.png');
  });

  testWidgets('checklist_items_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_768.png');
  });

  testWidgets('checklist_items_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_1024.png');
  });

  testWidgets('checklist_items_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_1440.png');
  });

  testWidgets('checklist_items_loading', (tester) async {
    final completer = Completer<List<PlatformItem>>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: checklistTestMessages,
        extra: [
          categoriesProvider.overrideWith((ref) async => w4aCategoriesFixture),
          itemsProvider.overrideWith((ref, query) => completer.future),
          configHealthProvider.overrideWith(
            (ref) async => w4aHealthIssuesFixture,
          ),
        ],
      ),
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_loading.png');
  });

  testWidgets('checklist_items_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: checklistTestMessages,
        extra: [
          categoriesProvider.overrideWith((ref) async => w4aCategoriesFixture),
          itemsProvider.overrideWith(
            (ref, query) async => const <PlatformItem>[],
          ),
          configHealthProvider.overrideWith(
            (ref) async => w4aHealthIssuesFixture,
          ),
        ],
      ),
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_empty.png');
  });

  testWidgets('checklist_items_no_results', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(initialQuery: 'nonexistent'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_no_results.png');
  });

  testWidgets('checklist_items_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: checklistTestMessages,
        extra: [
          categoriesProvider.overrideWith((ref) async => w4aCategoriesFixture),
          itemsProvider.overrideWith(
            (ref, query) async => throw StateError('net'),
          ),
          configHealthProvider.overrideWith(
            (ref) async => w4aHealthIssuesFixture,
          ),
        ],
      ),
      messages: checklistTestMessages,
      child: const MasterLibraryScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/checklist_items_error.png');
  });

  testWidgets('categories_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const CategoriesScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/categories_390.png');
  });

  testWidgets('categories_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const CategoriesScreen(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/categories_1440.png');
  });

  testWidgets('categories_add_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const CategoriesScreen(),
    );
    await tester.tap(find.byKey(const Key('categories-add-btn')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/categories_add_sheet.png');
  });

  testWidgets('categories_retire_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides,
      messages: checklistTestMessages,
      child: const CategoriesScreen(),
    );
    await tester.tap(find.byKey(const Key('category-retire-cat-1')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/categories_retire_sheet.png');
  });
}
