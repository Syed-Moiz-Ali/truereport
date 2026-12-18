import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/master_library/option_sets_page.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'option_sets_test.dart';

/// First value retire answers in-use (like the server), the retry succeeds.
class _ShotApi extends RecordingOptionSetsApi {
  int retireCalls = 0;

  @override
  Future<OptionValue> retireOptionValue(
    String setId,
    String valueId, {
    String? replacementCode,
  }) async {
    retireCalls++;
    if (retireCalls == 1) {
      throw const ApiFailure(
        code: 'OPTION_IN_USE',
        messageKey: 'error.conflict',
        statusCode: 409,
        detail: 'Option value is in use; provide a replacement code before retiring',
      );
    }
    return sets.first.values.first;
  }
}

void main() {
  List<Override> overrides({
    List<OptionSet>? sets,
    bool neverComplete = false,
    RecordingOptionSetsApi? api,
  }) => platformBaseOverrides(
    messages: optionSetsTestMessages,
    extra: [
      optionSetsProvider.overrideWith((_) {
        if (neverComplete) return Completer<List<OptionSet>>().future;
        return Future.value(sets ?? optionSetsFixture);
      }),
      if (api != null) platformConfigApiProvider.overrideWithValue(api),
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

  testWidgets('option_sets_codes_locked_detail', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(initialSetId: 'set-enum-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_codes_locked_detail.png');
  });

  testWidgets('option_sets_duplicate_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(initialSetId: 'set-1'),
    );
    await tester.tap(find.byKey(const Key('option-set-duplicate')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_duplicate_sheet.png');
  });

  testWidgets('option_sets_retire_set_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides(),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    await tester.tap(find.byKey(const Key('option-set-row-FLUID_CONDITION')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('option-set-retire')));
    await tester.tap(find.byKey(const Key('option-set-retire')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/option_sets_retire_set_390.png');
  });

  testWidgets('option_sets_retire_value_replace_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(api: _ShotApi()),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(initialSetId: 'set-1'),
    );
    await tester.tap(find.byKey(const Key('option-value-retire-CLEAN')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-value-retire-confirm')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(
      tester,
      'goldens/option_sets_retire_value_replace_1440.png',
    );
  });

  testWidgets('option_sets_retire_value_replace_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(api: _ShotApi()),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    await tester.tap(find.byKey(const Key('option-set-row-FLUID_CONDITION')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('option-value-retire-CLEAN')),
    );
    await tester.tap(find.byKey(const Key('option-value-retire-CLEAN')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-value-retire-confirm')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(
      tester,
      'goldens/option_sets_retire_value_replace_390_rtl.png',
    );
  });

  testWidgets('option_sets_retire_value_replace_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides(api: _ShotApi()),
      messages: optionSetsTestMessages,
      child: const OptionSetsPage(),
    );
    await tester.tap(find.byKey(const Key('option-set-row-FLUID_CONDITION')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('option-value-retire-CLEAN')),
    );
    await tester.tap(find.byKey(const Key('option-value-retire-CLEAN')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('option-value-retire-confirm')),
    );
    await tester.tap(find.byKey(const Key('option-value-retire-confirm')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(
      tester,
      'goldens/option_sets_retire_value_replace_390_200.png',
    );
  });
}
