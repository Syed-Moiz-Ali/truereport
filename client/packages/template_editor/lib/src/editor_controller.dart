import 'package:flutter/foundation.dart';

import 'editor_models.dart';

/// Mutable template-editor state shared by the platform and workshop editors.
///
/// Holds the ordered category list and the ordered selected-item list. Each
/// app keeps its own chrome, API and permission checks; this controller only
/// owns the editing rules that used to be duplicated in both builders.
class TemplateEditorController extends ChangeNotifier {
  final List<TemplateEditorCategory> _categories = <TemplateEditorCategory>[];
  final List<TemplateEditorItem> _items = <TemplateEditorItem>[];

  bool _hydrated = false;

  /// Ordered category rows.
  List<TemplateEditorCategory> get categories =>
      List<TemplateEditorCategory>.unmodifiable(_categories);

  /// Ordered selected items (flat list; per-category order is the relative
  /// order inside this list).
  List<TemplateEditorItem> get items =>
      List<TemplateEditorItem>.unmodifiable(_items);

  bool get isHydrated => _hydrated;

  /// Replaces the whole editor state.
  void hydrate({
    required Iterable<TemplateEditorCategory> categories,
    required Iterable<TemplateEditorItem> items,
  }) {
    _categories
      ..clear()
      ..addAll(categories);
    _items
      ..clear()
      ..addAll(items);
    _hydrated = true;
    notifyListeners();
  }

  /// Merges the categories served for a version, in served order, with the
  /// catalog categories the version does not contain yet, in catalog order.
  ///
  /// Existing rows keep their served [TemplateEditorCategory.included] flag;
  /// appended catalog rows keep the flag supplied by the caller (the platform
  /// editor passes `false`, the workshop editor does not use it).
  void hydrateCategories({
    required Iterable<TemplateEditorCategory> versionCategories,
    required Iterable<TemplateEditorCategory> catalogCategories,
  }) {
    final existing = <String>{
      for (final category in versionCategories) category.categoryId,
    };
    _categories
      ..clear()
      ..addAll(versionCategories)
      ..addAll(
        catalogCategories.where((c) => !existing.contains(c.categoryId)),
      );
    notifyListeners();
  }

  /// Replaces the selected items without touching categories.
  void setItems(Iterable<TemplateEditorItem> items) {
    _items
      ..clear()
      ..addAll(items);
    notifyListeners();
  }

  void setCategories(Iterable<TemplateEditorCategory> categories) {
    _categories
      ..clear()
      ..addAll(categories);
    notifyListeners();
  }

  TemplateEditorCategory? categoryById(String categoryId) {
    for (final category in _categories) {
      if (category.categoryId == categoryId) return category;
    }
    return null;
  }

  /// Toggles (or sets) a category's inclusion flag.
  void toggleCategoryIncluded(String categoryId, [bool? included]) {
    final index = _categories.indexWhere((c) => c.categoryId == categoryId);
    if (index < 0) return;
    final category = _categories[index];
    final next = included ?? !category.included;
    if (next == category.included) return;
    _categories[index] = category.copyWith(included: next);
    notifyListeners();
  }

  /// Moves a category by [delta] positions, clamped at the list edges.
  void moveCategory(int index, int delta) {
    if (index < 0 || index >= _categories.length) return;
    final target = index + delta;
    if (target < 0 || target >= _categories.length) return;
    final entry = _categories.removeAt(index);
    _categories.insert(target, entry);
    notifyListeners();
  }

  bool containsItemVersion(String itemVersionId) =>
      _items.any((e) => e.itemVersionId == itemVersionId);

  /// Adds [item] at the end. Returns false when its version is already held.
  bool addItem(TemplateEditorItem item) {
    if (containsItemVersion(item.itemVersionId)) return false;
    _items.add(item);
    notifyListeners();
    return true;
  }

  void removeItem(String itemVersionId) {
    final before = _items.length;
    _items.removeWhere((e) => e.itemVersionId == itemVersionId);
    if (_items.length != before) notifyListeners();
  }

  void removeItemsInCategory(String categoryId) {
    final before = _items.length;
    _items.removeWhere((e) => e.categoryId == categoryId);
    if (_items.length != before) notifyListeners();
  }

  /// Swaps an item with the previous/next item of the same category.
  ///
  /// This is the platform editor's rule: the two entries exchange positions in
  /// the flat list even when other categories sit between them.
  void moveItemInCategory(String categoryId, String itemVersionId, int delta) {
    final inCategory = <int>[
      for (var i = 0; i < _items.length; i++)
        if (_items[i].categoryId == categoryId) i,
    ];
    final position = inCategory.indexWhere(
      (i) => _items[i].itemVersionId == itemVersionId,
    );
    if (position < 0) return;
    final targetPosition = position + delta;
    if (targetPosition < 0 || targetPosition >= inCategory.length) return;
    final fromIndex = inCategory[position];
    final toIndex = inCategory[targetPosition];
    final moved = _items[fromIndex];
    _items[fromIndex] = _items[toIndex];
    _items[toIndex] = moved;
    notifyListeners();
  }

  /// Moves the selected row at [index] by [delta], only when the target row
  /// belongs to the same category.
  ///
  /// This is the workshop editor's rule: rows are always category-grouped, so
  /// a move is a remove/insert of adjacent rows.
  void moveSelected(int index, int delta) {
    if (index < 0 || index >= _items.length) return;
    final target = index + delta;
    if (target < 0 || target >= _items.length) return;
    if (_items[target].categoryId != _items[index].categoryId) return;
    final entry = _items.removeAt(index);
    _items.insert(target, entry);
    notifyListeners();
  }

  /// Reorders selected items to follow the category order, keeping the
  /// existing relative order inside a category.
  void sortItemsByCategoryOrder() {
    if (_categories.isEmpty) return;
    final categoryOrder = <String, int>{
      for (var i = 0; i < _categories.length; i++) _categories[i].categoryId: i,
    };
    final indexed = _items.asMap().entries.toList();
    indexed.sort((a, b) {
      final orderA = categoryOrder[a.value.categoryId] ?? 999999;
      final orderB = categoryOrder[b.value.categoryId] ?? 999999;
      if (orderA != orderB) return orderA.compareTo(orderB);
      return a.key.compareTo(b.key);
    });
    _items
      ..clear()
      ..addAll(indexed.map((e) => e.value));
    notifyListeners();
  }

  /// Adds every item of [items] that is not selected yet.
  void selectAllInCategory(
    String categoryId,
    Iterable<TemplateEditorItem> items,
  ) {
    var changed = false;
    for (final item in items) {
      if (!containsItemVersion(item.itemVersionId)) {
        _items.add(item);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  Set<String> get includedCategoryIds => <String>{
    for (final category in _categories)
      if (category.included) category.categoryId,
  };

  List<TemplateEditorItem> itemsInCategory(String categoryId) => [
    for (final item in _items)
      if (item.categoryId == categoryId) item,
  ];

  Map<String, int> get selectedCountByCategory {
    final counts = <String, int>{};
    for (final item in _items) {
      counts[item.categoryId] = (counts[item.categoryId] ?? 0) + 1;
    }
    return counts;
  }
}

/// Catalog options available to add into [categoryId].
///
/// Excludes options from other categories, options without a published
/// version, options whose code is already selected, and options whose cached
/// version id is already selected.
List<TemplateEditorItemOption> availableItemOptions({
  required String categoryId,
  required Iterable<TemplateEditorItemOption> catalog,
  required Iterable<TemplateEditorItem> selected,
  Map<String, String> resolvedVersionIds = const <String, String>{},
}) {
  final selectedCodes = <String>{for (final item in selected) item.code};
  final selectedVersionIds = <String>{
    for (final item in selected) item.itemVersionId,
  };
  return <TemplateEditorItemOption>[
    for (final option in catalog)
      if (option.categoryId == categoryId &&
          option.hasPublishedVersion &&
          !selectedCodes.contains(option.code) &&
          (resolvedVersionIds[option.itemId] == null ||
              !selectedVersionIds.contains(resolvedVersionIds[option.itemId])))
        option,
  ];
}

/// Case-insensitive client-side search over editor rows.
///
/// [searchTextOf] returns every searchable field for a row (localized labels,
/// code, ...); a blank query keeps everything.
List<T> filterItemsBySearch<T>({
  required Iterable<T> items,
  required String query,
  required Iterable<String> Function(T item) searchTextOf,
}) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return List<T>.of(items);
  return <T>[
    for (final item in items)
      if (searchTextOf(item)
          .any((text) => text.toLowerCase().contains(normalized)))
        item,
  ];
}
