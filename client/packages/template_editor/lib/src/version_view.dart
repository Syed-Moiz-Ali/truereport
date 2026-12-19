import 'editor_models.dart';

/// Groups a version's items by its included categories, preserving the
/// server's category order and item order.
///
/// Categories are matched to items by id first, then by display name (older
/// payloads only carried the name). Items whose category is not part of the
/// version are appended last, labelled from the item's category label.
///
/// [categoryIdOf] and [categoryLabelOf] read those fields from the app's own
/// item type, so the view keeps its rich model while the grouping rule lives
/// here once.
List<TemplateEditorCategoryGroup<T>> groupItemsByCategory<T>({
  required Iterable<TemplateEditorCategory> categories,
  required Iterable<T> items,
  required String Function(T item) categoryIdOf,
  required String Function(T item) categoryLabelOf,
}) {
  final byKey = <String, List<T>>{};
  for (final item in items) {
    final id = categoryIdOf(item);
    final key = id.isNotEmpty ? id : categoryLabelOf(item);
    byKey.putIfAbsent(key, () => <T>[]).add(item);
  }

  final groups = <TemplateEditorCategoryGroup<T>>[];
  final usedKeys = <String>{};
  final sortedCategories = <TemplateEditorCategory>[...categories]
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  for (final category in sortedCategories) {
    if (!category.included) continue;
    final grouped = byKey[category.categoryId] ?? byKey[category.name];
    if (grouped != null && grouped.isNotEmpty) {
      usedKeys
        ..add(category.categoryId)
        ..add(category.name);
      groups.add(
        TemplateEditorCategoryGroup<T>(
          categoryId: category.categoryId,
          name: category.name,
          items: List<T>.unmodifiable(grouped),
        ),
      );
    }
  }

  for (final entry in byKey.entries) {
    if (usedKeys.contains(entry.key)) continue;
    final firstLabel = categoryLabelOf(entry.value.first);
    groups.add(
      TemplateEditorCategoryGroup<T>(
        categoryId: entry.key,
        name: firstLabel.isNotEmpty ? firstLabel : '—',
        items: List<T>.unmodifiable(entry.value),
      ),
    );
  }
  return groups;
}
