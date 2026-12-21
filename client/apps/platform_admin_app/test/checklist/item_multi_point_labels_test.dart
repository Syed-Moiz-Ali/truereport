import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/master_library/item_multi_point_labels_section.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

const Map<String, String> _messages = <String, String>{
  'field.item.multiPoint': 'Multi-point item',
  'button.optionValue.add': 'Add value',
  'button.save': 'Save',
  'button.delete': 'Delete',
  'button.previous': 'Previous',
  'button.next': 'Next',
  'validation.required': 'Required.',
};

Future<List<List<String>>> _pumpSection(
  WidgetTester tester, {
  List<String> labels = const <String>[],
  bool editable = true,
}) async {
  final saved = <List<String>>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uiStringsProvider.overrideWithValue(
          UiStrings.fromRemoteEnglish(_messages),
        ),
      ],
      child: MaterialApp(
        theme: platformTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: MultiPointLabelsSection(
              labels: labels,
              editable: editable,
              onSave: (value) async => saved.add(value),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return saved;
}

String _fieldText(WidgetTester tester, int index) {
  final field = tester.widget<TextField>(
    find.descendant(
      of: find.byKey(Key('multi-point-label-field-$index')),
      matching: find.byType(TextField),
    ),
  );
  return field.controller!.text;
}

Future<void> _enter(WidgetTester tester, int index, String value) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(Key('multi-point-label-field-$index')),
      matching: find.byType(TextField),
    ),
    value,
  );
  await tester.pump();
}

void main() {
  testWidgets('an unset list previews and edits the served default', (
    tester,
  ) async {
    await _pumpSection(tester);
    for (var i = 0; i < defaultMultiPointLabels.length; i++) {
      expect(_fieldText(tester, i), defaultMultiPointLabels[i]);
      expect(find.byKey(Key('multi-point-label-pill-$i')), findsOneWidget);
    }
    expect(find.byKey(const Key('multi-point-label-field-4')), findsNothing);
  });

  testWidgets('configured labels render in their stored order', (tester) async {
    await _pumpSection(tester, labels: const <String>['LEFT', 'RIGHT']);
    expect(_fieldText(tester, 0), 'LEFT');
    expect(_fieldText(tester, 1), 'RIGHT');
    expect(find.byKey(const Key('multi-point-label-field-2')), findsNothing);
  });

  testWidgets('add appends a row and stops at twelve', (tester) async {
    await _pumpSection(tester, labels: const <String>['A', 'B']);
    await tester.tap(find.byKey(const Key('multi-point-label-add')));
    await tester.pump();
    expect(find.byKey(const Key('multi-point-label-field-2')), findsOneWidget);

    for (var i = 3; i <= 12; i++) {
      await tester.tap(find.byKey(const Key('multi-point-label-add')));
      await tester.pump();
    }
    expect(find.byKey(const Key('multi-point-label-field-11')), findsOneWidget);
    expect(find.byKey(const Key('multi-point-label-field-12')), findsNothing);
    final add = tester.widget<PtButton>(
      find.byKey(const Key('multi-point-label-add')),
    );
    expect(add.onPressed, isNull);
  });

  testWidgets('remove stops at two and reorder moves the row', (tester) async {
    await _pumpSection(tester, labels: const <String>['A', 'B', 'C']);

    await tester.tap(find.byKey(const Key('multi-point-label-down-0')));
    await tester.pump();
    expect(_fieldText(tester, 0), 'B');
    expect(_fieldText(tester, 1), 'A');

    await tester.tap(find.byKey(const Key('multi-point-label-remove-2')));
    await tester.pump();
    expect(find.byKey(const Key('multi-point-label-field-2')), findsNothing);

    await tester.tap(find.byKey(const Key('multi-point-label-remove-1')));
    await tester.pump();
    expect(find.byKey(const Key('multi-point-label-field-1')), findsOneWidget);
    final remove = tester.widget<PtIconButton>(
      find.byKey(const Key('multi-point-label-remove-0')),
    );
    expect(remove.onPressed, isNull);
  });

  testWidgets('blank and duplicate labels block the save', (tester) async {
    final saved = await _pumpSection(
      tester,
      labels: const <String>['LEFT', 'RIGHT'],
    );
    await _enter(tester, 1, 'left');
    await tester.tap(find.byKey(const Key('multi-point-label-save')));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(find.byKey(const Key('multi-point-label-error')), findsOneWidget);

    await _enter(tester, 1, ' ');
    await tester.tap(find.byKey(const Key('multi-point-label-save')));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(find.byKey(const Key('multi-point-label-error')), findsOneWidget);
  });

  testWidgets('save sends the trimmed list in order', (tester) async {
    final saved = await _pumpSection(
      tester,
      labels: const <String>[' LEFT ', 'Right'],
    );
    await tester.tap(find.byKey(const Key('multi-point-label-save')));
    await tester.pumpAndSettle();
    expect(saved, <List<String>>[
      <String>['LEFT', 'Right'],
    ]);
  });

  test('metadata JSON carries labels only when configured', () {
    final configured = ItemMetadata.fromJson(const <String, dynamic>{
      'itemId': 'i1',
      'multiPoint': true,
      'multiPointLabels': <String>['LEFT', 'RIGHT'],
    });
    expect(configured.multiPointLabels, <String>['LEFT', 'RIGHT']);
    expect(configured.toJson()['multiPointLabels'], <String>['LEFT', 'RIGHT']);

    final unset = ItemMetadata.fromJson(const <String, dynamic>{
      'itemId': 'i1',
      'multiPoint': true,
    });
    expect(unset.multiPointLabels, isEmpty);
    expect(unset.effectiveMultiPointLabels, defaultMultiPointLabels);
    expect(unset.toJson().containsKey('multiPointLabels'), isFalse);
  });
}
