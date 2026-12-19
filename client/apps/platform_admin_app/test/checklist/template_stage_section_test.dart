import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/templates/template_stage_section.dart';
import 'package:template_editor/template_editor.dart';

Future<void> _pumpSection(
  WidgetTester tester, {
  required TemplateEditorController editor,
  bool editable = true,
  Future<void> Function()? onSave,
}) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    UiStringsScope(
      strings: UiStrings.fromRemoteEnglish(),
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TemplateStageSection(
              controller: editor,
              editable: editable,
              saving: false,
              onSave: onSave ?? () async {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

TemplateEditorStage _stage(
  String name, {
  String? id,
  List<String> items = const [],
}) => TemplateEditorStage(
  id: id,
  code: id ?? '',
  name: name,
  itemVersionIds: items,
);

TemplateEditorItem _item(String versionId, {String? label}) =>
    TemplateEditorItem(
      itemVersionId: versionId,
      categoryId: 'cat-1',
      code: versionId.toUpperCase(),
      label: label ?? 'Item $versionId',
    );

void main() {
  testWidgets('adds, renames, assigns, reorders and removes stages', (
    tester,
  ) async {
    final editor = TemplateEditorController()
      ..setItems([_item('iv-1'), _item('iv-2')])
      ..setStages([_stage('Pre-drive', id: 'stage-1')]);
    var saves = 0;
    await _pumpSection(tester, editor: editor, onSave: () async => saves++);

    // Add a stage from the inline name field.
    await tester.enterText(
      find.byKey(const Key('template-stage-new-name')),
      'Road',
    );
    await tester.tap(find.byKey(const Key('template-stage-add')));
    await tester.pumpAndSettle();
    expect(editor.stages.map((s) => s.name), ['Pre-drive', 'Road']);

    // Rename keeps the server id of the edited stage.
    await tester.tap(find.byKey(const Key('template-stage-edit-0')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('template-stage-name-field')),
      'Pre',
    );
    await tester.tap(find.byKey(const Key('template-stage-name-save')));
    await tester.pumpAndSettle();
    expect(editor.stages.first.name, 'Pre');
    expect(editor.stages.first.id, 'stage-1');

    // Assign an item through the picker sheet.
    await tester.tap(find.byKey(const Key('template-stage-assign-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('template-stage-item-iv-1')));
    await tester.pumpAndSettle();
    expect(editor.stages.first.itemVersionIds, ['iv-1']);
    expect(
      find.byKey(const Key('template-stage-item-chip-iv-1')),
      findsOneWidget,
    );

    // Reorder moves the whole stage.
    await tester.tap(find.byKey(const Key('template-stage-down-0')));
    await tester.pumpAndSettle();
    expect(editor.stages.map((s) => s.name), ['Road', 'Pre']);

    // Removing the stage drops its assignment.
    await tester.tap(find.byKey(const Key('template-stage-remove-1')));
    await tester.pumpAndSettle();
    expect(editor.stages.map((s) => s.name), ['Road']);
    expect(editor.stageIndexOfItem('iv-1'), isNull);

    // Save hands persistence to the page.
    await tester.tap(find.byKey(const Key('template-builder-save-stages')));
    await tester.pumpAndSettle();
    expect(saves, 1);
  });

  testWidgets('prerequisite picker links one stage to another', (tester) async {
    final editor = TemplateEditorController()
      ..setStages([
        _stage('Pre-drive', id: 'stage-1'),
        _stage('Road', id: 'stage-2'),
      ]);
    await _pumpSection(tester, editor: editor);

    await tester.tap(find.byKey(const Key('template-stage-prerequisite-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pre-drive').last);
    await tester.pumpAndSettle();
    expect(editor.stages[1].prerequisiteStageCode, 'stage-1');

    // Clearing returns to no prerequisite.
    await tester.tap(find.byKey(const Key('template-stage-prerequisite-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.clear_rounded).last);
    await tester.pumpAndSettle();
    expect(editor.stages[1].prerequisiteStageCode, isNull);
  });

  testWidgets('read-only renders stages without edit controls', (tester) async {
    final editor = TemplateEditorController()
      ..setStages([
        _stage('Pre-drive', id: 'stage-1', items: ['iv-1']),
      ]);
    await _pumpSection(tester, editor: editor, editable: false);

    expect(find.text('Pre-drive'), findsOneWidget);
    expect(find.byKey(const Key('template-builder-save-stages')), findsNothing);
    expect(find.byKey(const Key('template-stage-add')), findsNothing);
    expect(find.byKey(const Key('template-stage-edit-0')), findsNothing);
    expect(find.byKey(const Key('template-stage-remove-0')), findsNothing);
  });
}
