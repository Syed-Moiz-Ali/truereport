import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/master_library/option_sets_page.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'option_sets_test.dart';

void main() {
  List<Override> overrides({
    List<OptionSet>? sets,
    bool neverComplete = false,
  }) => platformBaseOverrides(
    messages: optionSetsTestMessages,
    extra: [
      optionSetsProvider.overrideWith((_) {
        if (neverComplete) return Completer<List<OptionSet>>().future;
        return Future.value(sets ?? optionSetsFixture);
      }),
    ],
  );

  testWidgets('option_sets_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_390.png');
  });

  testWidgets('option_sets_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_390_rtl.png');
  });

  testWidgets('option_sets_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_390_200.png');
  });

  testWidgets('option_sets_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_1024.png');
  });

  testWidgets('option_sets_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_1440.png');
  });

  testWidgets('option_sets_loading', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(neverComplete: true),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_loading.png');
  });

  testWidgets('option_sets_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(sets: const []),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_empty.png');
  });

  testWidgets('option_sets_locked_detail', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(initialSetId: 'set-status-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_locked_detail.png');
  });

  testWidgets('option_sets_set_editor', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    await tester.tap(find.byKey(const Key('option-set-add')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_set_editor.png');
  });

  testWidgets('option_sets_value_editor', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    await tester.tap(find.byKey(const Key('option-value-add')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_value_editor.png');
  });

  testWidgets('option_sets_set_sheet_phone', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    await tester.tap(find.byKey(const Key('option-set-row-FLUID_CONDITION')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_set_sheet_phone.png');
  });
}
