import 'package:api_client/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';

import 'option_sets_test.dart';

/// Base recorder plus scripted retire failures, so the replacement step can
/// be driven exactly like the server drives it (probe, then retry).
class _FlowsApi extends RecordingOptionSetsApi {
  _FlowsApi({super.sets});

  final List<Object> retireErrors = <Object>[];
  final List<String?> retireReplacementCodes = <String?>[];
  Object? addValueError;

  @override
  Future<OptionValue> retireOptionValue(
    String setId,
    String valueId, {
    String? replacementCode,
  }) async {
    retireReplacementCodes.add(replacementCode);
    if (retireErrors.isNotEmpty) throw retireErrors.removeAt(0);
    return sets.first.values.first;
  }

  @override
  Future<OptionValue> addOptionValue(
    String setId,
    Map<String, dynamic> body,
  ) async {
    if (addValueError != null) throw addValueError!;
    return super.addOptionValue(setId, body);
  }
}

const ApiFailure _inUse = ApiFailure(
  code: 'OPTION_IN_USE',
  messageKey: 'error.conflict',
  statusCode: 409,
  detail: 'Option value is in use; provide a replacement code before retiring',
);

Finder _input(Key key) =>
    find.descendant(of: find.byKey(key), matching: find.byType(TextField));

OptionSet _fluidSet({List<Map<String, dynamic>>? values}) => optionSetFixture(
  id: 'set-1',
  code: 'FLUID_CONDITION',
  name: 'Fluid condition',
  values:
      values ??
      <Map<String, dynamic>>[
        ...valueRows(const ['CLEAN']),
        <String, dynamic>{
          'id': 'val-old',
          'code': 'OLD',
          'label': 'old',
          'status': 'RETIRED',
          'sortOrder': 2,
        },
        <String, dynamic>{
          'id': 'val-dark',
          'code': 'DARK',
          'label': 'dark',
          'status': 'ACTIVE',
          'sortOrder': 1,
        },
      ],
);

void main() {
  testWidgets('retire value confirms once and sends no replacement', (
    tester,
  ) async {
    final api = _FlowsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);

    await tester.tap(find.byKey(const Key('option-value-retire-CLEAN')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-value-retire-sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('option-value-retire-confirm')));
    await tester.pumpAndSettle();
    expect(api.retireReplacementCodes, <String?>[null]);
    expect(find.byKey(const Key('option-value-retire-sheet')), findsNothing);
  });

  testWidgets(
    'retire in use reveals the replacement step and retries with it',
    (tester) async {
      final api = _FlowsApi(sets: [_fluidSet()])..retireErrors.add(_inUse);
      await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);

      await tester.tap(find.byKey(const Key('option-value-retire-CLEAN')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('option-value-retire-confirm')));
      await tester.pumpAndSettle();

      // The server's in-use answer turns the confirm into a replacement step.
      expect(
        find.byKey(const Key('option-value-retire-in-use')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('option-value-retire-replace')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('option-value-retire-replacement')),
      );
      await tester.pumpAndSettle();
      // Retired and self values are never offered as replacements.
      expect(find.text('old · OLD'), findsNothing);
      expect(find.text('clean · CLEAN'), findsNothing);
      await tester.tap(find.text('dark · DARK').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('option-value-retire-replace')));
      await tester.pumpAndSettle();

      expect(api.retireReplacementCodes, <String?>[null, 'DARK']);
      expect(find.byKey(const Key('option-value-retire-sheet')), findsNothing);
    },
  );

  testWidgets('cancelling the replacement step retires nothing more', (
    tester,
  ) async {
    final api = _FlowsApi(sets: [_fluidSet()])..retireErrors.add(_inUse);
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);
    await tester.tap(find.byKey(const Key('option-value-retire-CLEAN')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-value-retire-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.retireReplacementCodes.length, 1);
    expect(find.byKey(const Key('option-value-retire-sheet')), findsNothing);
  });

  testWidgets('retire set states consequences before writing', (tester) async {
    final api = _FlowsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);
    await tester.tap(find.byKey(const Key('option-set-retire')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('option-set-retire-sheet')), findsOneWidget);
    expect(find.text('Retire this item?'), findsOneWidget);
    expect(api.retireSetCalls, isEmpty);
    await tester.tap(find.byKey(const Key('option-set-retire-confirm')));
    await tester.pumpAndSettle();
    expect(api.retireSetCalls, <String>['set-1']);
  });

  testWidgets('duplicate is reachable from a row and previews what it copies', (
    tester,
  ) async {
    final api = _FlowsApi(sets: [_fluidSet()]);
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);
    await tester.tap(
      find.byKey(const Key('option-set-row-menu-FLUID_CONDITION')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('option-set-row-copy-FLUID_CONDITION')),
    );
    await tester.pumpAndSettle();

    final sheet = find.byKey(const Key('option-set-duplicate-sheet'));
    expect(sheet, findsOneWidget);
    expect(find.text('FLUID_CONDITION_COPY'), findsNothing);
    expect(find.byKey(const Key('option-set-duplicate-code')), findsOneWidget);
    // Two active values copied, the retired one stated as skipped.
    expect(
      find.descendant(of: sheet, matching: find.text('2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('1')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('option-set-duplicate-confirm')));
    await tester.pumpAndSettle();
    expect(api.createSetCalls.single['status'], 'DRAFT');
    expect(
      api.createSetCalls.single.containsKey('code'),
      isFalse,
      reason: 'DEC-01: the backend mints the code',
    );
    expect(api.createSetCalls.single['copyOf'], 'set-1');
    expect(api.addValueCalls.map((call) => call.body['code']), <String>[
      'CLEAN',
      'DARK',
    ]);
    // The copy is a new set: the source list is untouched.
    expect(api.sets.single.values.length, 3);
  });

  testWidgets('create sends per-language value translations', (tester) async {
    final api = _FlowsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);
    await tester.tap(find.byKey(const Key('option-set-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      _input(const Key('option-set-name')),
      'Brake Fluid Grade',
    );
    await tester.tap(find.byKey(const Key('option-set-draft-value-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-set-draft-value-0')),
        matching: find.byType(TextField),
      ),
      'Low',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('option-set-draft-value-0-translate')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      _input(const Key('option-set-draft-value-0-translation-ar')),
      'منخفض',
    );
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();

    expect(api.addValueCalls.single.body['translations'], <String, dynamic>{
      'label': <String, String>{'ar': 'منخفض'},
    });
  });

  testWidgets('a value failure keeps the created set and names it', (
    tester,
  ) async {
    final api = _FlowsApi()
      ..addValueError = const ApiFailure(
        code: 'OPTION_VALUE_EXISTS',
        messageKey: 'error.conflict',
        statusCode: 409,
        detail: 'Option value code already exists',
      );
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);
    await tester.tap(find.byKey(const Key('option-set-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      _input(const Key('option-set-name')),
      'Brake Fluid Grade',
    );
    await tester.tap(find.byKey(const Key('option-set-draft-value-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('option-set-draft-value-0')),
        matching: find.byType(TextField),
      ),
      'Low',
    );
    await tester.tap(find.byKey(const Key('option-set-editor-save')));
    await tester.pumpAndSettle();

    expect(api.createSetCalls.length, 1);
    expect(
      find.textContaining('Option value code already exists'),
      findsOneWidget,
    );
  });

  testWidgets('each lock reason renders its own explanation', (tester) async {
    final api = _FlowsApi();
    await pumpOptionSetsRouter(tester, size: const Size(1440, 900), api: api);

    await tester.tap(find.byKey(const Key('option-set-row-JOB_STATUS')));
    await tester.pumpAndSettle();
    expect(
      find.text('Platform-owned lifecycle statuses by type.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('option-set-row-SEVERITY')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Codes are fixed by the backend. You can edit labels and order.',
      ),
      findsOneWidget,
    );
  });
}
