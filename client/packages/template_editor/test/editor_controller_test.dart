import 'package:flutter_test/flutter_test.dart';
import 'package:template_editor/template_editor.dart';

TemplateEditorCategory _cat(
  String id, {
  String? name,
  bool included = true,
  int sortOrder = 0,
}) => TemplateEditorCategory(
  categoryId: id,
  code: id.toUpperCase(),
  name: name ?? id,
  included: included,
  sortOrder: sortOrder,
);

TemplateEditorItem _item(String versionId, String categoryId, {String? code}) =>
    TemplateEditorItem(
      itemVersionId: versionId,
      categoryId: categoryId,
      code: code ?? versionId,
      label: 'Item $versionId',
    );

void main() {
  group('hydration', () {
    test(
      'merges version categories first, then missing catalog categories',
      () {
        final controller = TemplateEditorController();
        controller.hydrateCategories(
          versionCategories: [_cat('b', included: true)],
          catalogCategories: [_cat('a'), _cat('b'), _cat('c', included: false)],
        );

        expect(controller.categories.map((c) => c.categoryId), ['b', 'a', 'c']);
        expect(controller.categories.first.included, isTrue);
        expect(controller.categories.last.included, isFalse);
      },
    );

    test('hydrate replaces both lists and reports hydration', () {
      final controller = TemplateEditorController();
      expect(controller.isHydrated, isFalse);
      controller.hydrate(categories: [_cat('a')], items: [_item('iv-1', 'a')]);
      expect(controller.isHydrated, isTrue);
      expect(controller.categories, hasLength(1));
      expect(controller.items, hasLength(1));

      controller.hydrate(categories: [], items: []);
      expect(controller.categories, isEmpty);
      expect(controller.items, isEmpty);
    });

    test('notifies listeners on mutation', () {
      final controller = TemplateEditorController();
      var calls = 0;
      controller.addListener(() => calls++);
      controller.hydrateCategories(
        versionCategories: const <TemplateEditorCategory>[],
        catalogCategories: [_cat('a')],
      );
      controller.toggleCategoryIncluded('a');
      controller.addItem(_item('iv-1', 'a'));
      controller.moveCategory(0, 1); // clamped, no notification
      expect(calls, 3);
    });
  });

  group('categories', () {
    test('toggle flips and sets inclusion', () {
      final controller = TemplateEditorController()
        ..hydrateCategories(
          versionCategories: [_cat('a', included: true)],
          catalogCategories: const <TemplateEditorCategory>[],
        );

      controller.toggleCategoryIncluded('a');
      expect(controller.categoryById('a')!.included, isFalse);
      controller.toggleCategoryIncluded('a', true);
      expect(controller.categoryById('a')!.included, isTrue);
      controller.toggleCategoryIncluded('missing');
      expect(controller.categories, hasLength(1));
    });

    test('move reorders within bounds', () {
      final controller = TemplateEditorController()
        ..hydrate(
          categories: [_cat('a'), _cat('b'), _cat('c')],
          items: const <TemplateEditorItem>[],
        );

      controller.moveCategory(2, -1);
      expect(controller.categories.map((c) => c.categoryId), ['a', 'c', 'b']);
      controller.moveCategory(0, -1); // no-op
      controller.moveCategory(2, 1); // no-op
      expect(controller.categories.map((c) => c.categoryId), ['a', 'c', 'b']);
    });
  });

  group('items', () {
    test('add ignores duplicate versions, remove is exact', () {
      final controller = TemplateEditorController()
        ..hydrate(categories: [_cat('a')], items: []);

      expect(controller.addItem(_item('iv-1', 'a')), isTrue);
      expect(controller.addItem(_item('iv-1', 'a')), isFalse);
      expect(controller.addItem(_item('iv-2', 'a')), isTrue);
      expect(controller.items.map((e) => e.itemVersionId), ['iv-1', 'iv-2']);

      controller.removeItem('iv-1');
      expect(controller.items.map((e) => e.itemVersionId), ['iv-2']);
    });

    test('removeItemsInCategory only clears that category', () {
      final controller = TemplateEditorController()
        ..hydrate(
          categories: [_cat('a'), _cat('b')],
          items: [_item('iv-1', 'a'), _item('iv-2', 'a'), _item('iv-3', 'b')],
        );

      controller.removeItemsInCategory('a');
      expect(controller.items.map((e) => e.itemVersionId), ['iv-3']);
    });

    test('platform move swaps same-category entries across the flat list', () {
      final controller = TemplateEditorController()
        ..hydrate(
          categories: [_cat('a'), _cat('b')],
          items: [
            _item('a1', 'a'),
            _item('b1', 'b'),
            _item('a2', 'a'),
            _item('a3', 'a'),
          ],
        );

      controller.moveItemInCategory('a', 'a1', 1);
      expect(controller.items.map((e) => e.itemVersionId), [
        'a2',
        'b1',
        'a1',
        'a3',
      ]);
      controller.moveItemInCategory('a', 'a1', -1);
      expect(controller.items.map((e) => e.itemVersionId), [
        'a1',
        'b1',
        'a2',
        'a3',
      ]);
      controller.moveItemInCategory('a', 'a1', -1); // clamped
      expect(controller.items.map((e) => e.itemVersionId), [
        'a1',
        'b1',
        'a2',
        'a3',
      ]);
    });

    test('workshop move only swaps adjacent rows of the same category', () {
      final controller = TemplateEditorController()
        ..hydrate(
          categories: [_cat('a'), _cat('b')],
          items: [_item('a1', 'a'), _item('a2', 'a'), _item('b1', 'b')],
        );

      controller.moveSelected(1, -1);
      expect(controller.items.map((e) => e.itemVersionId), ['a2', 'a1', 'b1']);
      controller.moveSelected(1, 1); // target is another category
      expect(controller.items.map((e) => e.itemVersionId), ['a2', 'a1', 'b1']);
      controller.moveSelected(2, -1); // adjacent different category
      expect(controller.items.map((e) => e.itemVersionId), ['a2', 'a1', 'b1']);
    });

    test('sort follows category order and keeps in-category order', () {
      final controller = TemplateEditorController()
        ..hydrate(
          categories: [_cat('b'), _cat('a')],
          items: [_item('a1', 'a'), _item('b1', 'b'), _item('a2', 'a')],
        );

      controller.sortItemsByCategoryOrder();
      expect(controller.items.map((e) => e.itemVersionId), ['b1', 'a1', 'a2']);
    });

    test('selectAll adds only missing items', () {
      final controller = TemplateEditorController()
        ..hydrate(categories: [_cat('a')], items: [_item('iv-1', 'a')]);

      controller.selectAllInCategory('a', [
        _item('iv-1', 'a'),
        _item('iv-2', 'a'),
      ]);
      expect(controller.items.map((e) => e.itemVersionId), ['iv-1', 'iv-2']);
    });

    test('counts and category lookups', () {
      final controller = TemplateEditorController()
        ..hydrate(
          categories: [_cat('a'), _cat('b', included: false)],
          items: [_item('iv-1', 'a'), _item('iv-2', 'a'), _item('iv-3', 'b')],
        );

      expect(controller.selectedCountByCategory, {'a': 2, 'b': 1});
      expect(controller.itemsInCategory('a'), hasLength(2));
      expect(controller.includedCategoryIds, {'a'});
    });
  });

  group('catalog', () {
    TemplateEditorItemOption option(
      String id, {
      required String categoryId,
      String? code,
      String? versionId,
      bool published = true,
    }) => TemplateEditorItemOption(
      itemId: id,
      categoryId: categoryId,
      code: code ?? id,
      label: 'Label $id',
      versionId: versionId,
      hasPublishedVersion: published,
    );

    test('available options exclude other categories and unpublished', () {
      final available = availableItemOptions(
        categoryId: 'a',
        catalog: [
          option('1', categoryId: 'a'),
          option('2', categoryId: 'b'),
          option('3', categoryId: 'a', published: false),
        ],
        selected: const <TemplateEditorItem>[],
      );
      expect(available.map((e) => e.itemId), ['1']);
    });

    test('available options exclude selected codes and cached versions', () {
      final available = availableItemOptions(
        categoryId: 'a',
        catalog: [
          option('1', categoryId: 'a', code: 'C1', versionId: 'iv-1'),
          option('2', categoryId: 'a', code: 'C2', versionId: 'iv-2'),
          option('3', categoryId: 'a', code: 'C3'),
        ],
        selected: [_item('iv-2', 'a', code: 'C1')],
        resolvedVersionIds: {'2': 'iv-2', '3': 'iv-2'},
      );
      // 1 excluded by code, 2 and 3 excluded by cached selected version.
      expect(available, isEmpty);
    });

    test('search matches any searchable field case-insensitively', () {
      final rows = [
        (id: '1', text: <String>['Engine Oil', 'ENG-01']),
        (id: '2', text: <String>['Brake Pads', 'BRK-01']),
      ];
      List<String> idsFor(String query) => filterItemsBySearch(
        items: rows,
        query: query,
        searchTextOf: (row) => row.text,
      ).map((row) => row.id).toList();

      expect(idsFor('eng'), ['1']);
      expect(idsFor('BRK'), ['2']);
      expect(idsFor('  '), ['1', '2']);
      expect(idsFor('missing'), isEmpty);
    });
  });

  group('stages', () {
    TemplateEditorStage stage(
      String name, {
      String? id,
      List<String> items = const [],
    }) => TemplateEditorStage(
      id: id,
      code: id ?? '',
      name: name,
      itemVersionIds: items,
    );

    test('add ignores blank names and keeps list order', () {
      final controller = TemplateEditorController();
      expect(controller.addStage('   '), isFalse);
      expect(controller.addStage(' Pre-drive '), isTrue);
      controller.addStage('Road');
      expect(controller.stages.map((s) => s.name), ['Pre-drive', 'Road']);
      expect(controller.stages.map((s) => s.sortOrder), [0, 1]);
      expect(controller.stages.first.code, isEmpty);
    });

    test('rename keeps identity and ignores blanks', () {
      final controller = TemplateEditorController()
        ..setStages([stage('Pre-drive', id: 'stage-1')]);
      controller.renameStage(0, 'Road');
      controller.renameStage(0, '  ');
      expect(controller.stages.single.name, 'Road');
      expect(controller.stages.single.id, 'stage-1');
    });

    test('move clamps at edges and reindexes', () {
      final controller = TemplateEditorController()
        ..setStages([stage('A'), stage('B'), stage('C')]);
      controller.moveStage(0, 1);
      expect(controller.stages.map((s) => s.name), ['B', 'A', 'C']);
      expect(controller.stages.map((s) => s.sortOrder), [0, 1, 2]);
      controller.moveStage(0, -1); // clamped
      expect(controller.stages.map((s) => s.name), ['B', 'A', 'C']);
    });

    test('remove drops the stage and its assignments', () {
      final controller = TemplateEditorController()
        ..setStages([
          stage('A', items: ['iv-1']),
          stage('B'),
        ]);
      controller.removeStage(0);
      expect(controller.stages.map((s) => s.name), ['B']);
      expect(controller.stageIndexOfItem('iv-1'), isNull);
    });

    test('an item belongs to at most one stage', () {
      final controller = TemplateEditorController()
        ..setItems([_item('iv-1', 'a')])
        ..setStages([stage('A'), stage('B')]);
      controller.assignItemToStage(0, 'iv-1');
      controller.assignItemToStage(1, 'iv-1');
      expect(controller.stages[0].itemVersionIds, isEmpty);
      expect(controller.stages[1].itemVersionIds, ['iv-1']);
      expect(controller.stageIndexOfItem('iv-1'), 1);
      expect(controller.unassignedItems, isEmpty);
    });

    test('removing an item unassigns it from its stage', () {
      final controller = TemplateEditorController()
        ..setItems([_item('iv-1', 'a'), _item('iv-2', 'a')])
        ..setStages([stage('A')]);
      controller.assignItemToStage(0, 'iv-1');
      controller.assignItemToStage(0, 'iv-2');
      controller.removeItem('iv-1');
      expect(controller.stages.single.itemVersionIds, ['iv-2']);
      expect(controller.unassignedItems, isEmpty);
    });

    test('hydrate accepts stages and setStages replaces them', () {
      final controller = TemplateEditorController()
        ..hydrate(categories: [], items: [], stages: [stage('A')]);
      expect(controller.stages.single.name, 'A');
      controller.setStages([stage('B'), stage('C')]);
      expect(controller.stages.map((s) => s.name), ['B', 'C']);
    });

    test('prerequisite is set, preserved by edits and cleared on removal', () {
      final controller = TemplateEditorController()
        ..setItems([_item('iv-1', 'a')])
        ..setStages([
          stage('Pre', id: 'stage-1'),
          stage('Road', id: 'stage-2'),
        ]);
      controller.setStagePrerequisite(1, 'stage-1');
      expect(controller.stages[1].prerequisiteStageCode, 'stage-1');

      // Rename/reorder/item assignment never drop it.
      controller.renameStage(1, 'Road test');
      controller.assignItemToStage(1, 'iv-1');
      expect(controller.stages[1].prerequisiteStageCode, 'stage-1');

      // Removing the prerequisite stage clears the dangling reference.
      controller.removeStage(0);
      expect(controller.stages.single.prerequisiteStageCode, isNull);

      controller.setStagePrerequisite(0, '  ');
      expect(controller.stages.single.prerequisiteStageCode, isNull);
    });
  });
}
