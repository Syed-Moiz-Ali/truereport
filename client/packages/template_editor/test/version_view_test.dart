import 'package:flutter_test/flutter_test.dart';
import 'package:template_editor/template_editor.dart';

TemplateEditorCategory _cat(
  String id,
  String name, {
  int sortOrder = 0,
  bool included = true,
}) => TemplateEditorCategory(
  categoryId: id,
  code: id.toUpperCase(),
  name: name,
  included: included,
  sortOrder: sortOrder,
);

TemplateEditorItem _item(
  String versionId, {
  String categoryId = '',
  String categoryLabel = '',
}) => TemplateEditorItem(
  itemVersionId: versionId,
  categoryId: categoryId,
  categoryLabel: categoryLabel,
  code: versionId,
  label: 'Item $versionId',
);

List<TemplateEditorCategoryGroup<TemplateEditorItem>> _group(
  List<TemplateEditorCategory> categories,
  List<TemplateEditorItem> items,
) => groupItemsByCategory<TemplateEditorItem>(
  categories: categories,
  items: items,
  categoryIdOf: (item) => item.categoryId,
  categoryLabelOf: (item) => item.categoryLabel,
);

void main() {
  test('groups by included category in sort order', () {
    final groups = _group(
      [_cat('b', 'Brakes', sortOrder: 2), _cat('a', 'Engine', sortOrder: 1)],
      [
        _item('iv-b1', categoryId: 'b'),
        _item('iv-a1', categoryId: 'a'),
        _item('iv-a2', categoryId: 'a'),
      ],
    );

    expect(groups.map((g) => g.name), ['Engine', 'Brakes']);
    expect(groups.first.items.map((i) => i.itemVersionId), ['iv-a1', 'iv-a2']);
  });

  test('matches by category id first, then by name; keeps excluded items', () {
    final groups = _group(
      [
        _cat('a', 'Engine', sortOrder: 1),
        _cat('b', 'Brakes', sortOrder: 2, included: false),
        _cat('c', 'Tyres', sortOrder: 3),
      ],
      [
        _item('iv-1', categoryId: 'a'),
        _item('iv-2', categoryId: 'b', categoryLabel: 'Brakes'),
        _item('iv-3', categoryId: '', categoryLabel: 'Tyres'),
      ],
    );

    expect(groups.map((g) => g.name), ['Engine', 'Tyres', 'Brakes']);
    expect(groups.first.items.map((i) => i.itemVersionId), ['iv-1']);
    expect(groups[1].items.map((i) => i.itemVersionId), ['iv-3']);
    expect(groups.last.items.map((i) => i.itemVersionId), ['iv-2']);
  });

  test('appends orphan items last with their category label', () {
    final groups = _group(
      [_cat('a', 'Engine')],
      [
        _item('iv-1', categoryId: 'a'),
        _item('iv-x', categoryId: 'unknown', categoryLabel: 'Tyres'),
      ],
    );

    expect(groups.map((g) => g.name), ['Engine', 'Tyres']);
    expect(groups.last.items.single.itemVersionId, 'iv-x');
  });

  test('falls back to a dash when an orphan has no label', () {
    final groups = _group(const <TemplateEditorCategory>[], [
      _item('iv-x', categoryId: 'unknown'),
    ]);

    expect(groups.single.name, '—');
  });
}
