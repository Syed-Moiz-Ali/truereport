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
  final List<TemplateEditorStage> _stages = <TemplateEditorStage>[];

  bool _hydrated = false;

  /// Ordered category rows.
  List<TemplateEditorCategory> get categories =>
      List<TemplateEditorCategory>.unmodifiable(_categories);

  /// Ordered selected items (flat list; per-category order is the relative
  /// order inside this list).
  List<TemplateEditorItem> get items =>
      List<TemplateEditorItem>.unmodifiable(_items);

  /// TPL4-01: optional ordered stages (empty = no stage configuration).
  List<TemplateEditorStage> get stages =>
      List<TemplateEditorStage>.unmodifiable(_stages);

  bool get isHydrated => _hydrated;

  /// Replaces the whole editor state.
  void hydrate({
    required Iterable<TemplateEditorCategory> categories,
    required Iterable<TemplateEditorItem> items,
    Iterable<TemplateEditorStage> stages = const <TemplateEditorStage>[],
  }) {
    _categories
      ..clear()
      ..addAll(categories);
    _items
      ..clear()
      ..addAll(items);
    _stages
      ..clear()
      ..addAll(stages);
    _hydrated = true;
    notifyListeners();
  }

  /// TPL4-01: replaces the stage list (kept separate from category hydration,
  /// which both apps call on their own schedule).
  void setStages(Iterable<TemplateEditorStage> stages) {
    _stages
      ..clear()
      ..addAll(stages);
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
    _unassignItem(itemVersionId);
    if (_items.length != before) notifyListeners();
  }

  void removeItemsInCategory(String categoryId) {
    final removed = <String>[
      for (final item in _items)
        if (item.categoryId == categoryId) item.itemVersionId,
    ];
    final before = _items.length;
    _items.removeWhere((e) => e.categoryId == categoryId);
    for (final itemVersionId in removed) {
      _unassignItem(itemVersionId);
    }
    if (_items.length != before) notifyListeners();
  }

  // ------------------------------------------------------------------ stages

  /// Adds an empty stage at the end. Blank names are ignored.
  bool addStage(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    _stages.add(
      TemplateEditorStage(code: '', name: trimmed, sortOrder: _stages.length),
    );
    notifyListeners();
    return true;
  }

  void renameStage(int index, String name) {
    if (index < 0 || index >= _stages.length) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == _stages[index].name) return;
    _stages[index] = _stages[index].copyWith(name: trimmed);
    notifyListeners();
  }

  /// Removes a stage; its item assignments disappear with it and stages that
  /// depended on it lose their prerequisite (a dangling reference is rejected
  /// by the server).
  void removeStage(int index) {
    if (index < 0 || index >= _stages.length) return;
    final removedCode = _stages[index].code;
    _stages.removeAt(index);
    if (removedCode.isNotEmpty) {
      for (var i = 0; i < _stages.length; i++) {
        if (_stages[i].prerequisiteStageCode == removedCode) {
          _stages[i] = _stageWithPrerequisite(_stages[i], null);
        }
      }
    }
    _reindexStages();
    notifyListeners();
  }

  /// TPL4-02: sets (or clears, null/blank) the prerequisite of one stage.
  void setStagePrerequisite(int index, String? code) {
    if (index < 0 || index >= _stages.length) return;
    final trimmed = code?.trim();
    final value = trimmed == null || trimmed.isEmpty ? null : trimmed;
    if (_stages[index].prerequisiteStageCode == value) return;
    _stages[index] = _stageWithPrerequisite(_stages[index], value);
    notifyListeners();
  }

  TemplateEditorStage _stageWithPrerequisite(
    TemplateEditorStage stage,
    String? code,
  ) => TemplateEditorStage(
    id: stage.id,
    code: stage.code,
    name: stage.name,
    nameAr: stage.nameAr,
    sortOrder: stage.sortOrder,
    itemVersionIds: stage.itemVersionIds,
    prerequisiteStageCode: code,
  );

  /// Moves a stage by [delta] positions, clamped at the list edges.
  void moveStage(int index, int delta) {
    if (index < 0 || index >= _stages.length) return;
    final target = index + delta;
    if (target < 0 || target >= _stages.length) return;
    final stage = _stages.removeAt(index);
    _stages.insert(target, stage);
    _reindexStages();
    notifyListeners();
  }

  /// Assigns [itemVersionId] to the stage at [stageIndex], removing it from
  /// any other stage first (an item belongs to at most one stage).
  void assignItemToStage(int stageIndex, String itemVersionId) {
    if (stageIndex < 0 || stageIndex >= _stages.length) return;
    _unassignItem(itemVersionId);
    final stage = _stages[stageIndex];
    _stages[stageIndex] = stage.copyWith(
      itemVersionIds: [...stage.itemVersionIds, itemVersionId],
    );
    notifyListeners();
  }

  void unassignItem(String itemVersionId) {
    if (_unassignItem(itemVersionId)) notifyListeners();
  }

  bool _unassignItem(String itemVersionId) {
    var changed = false;
    for (var i = 0; i < _stages.length; i++) {
      final stage = _stages[i];
      if (stage.itemVersionIds.contains(itemVersionId)) {
        _stages[i] = stage.copyWith(
          itemVersionIds: stage.itemVersionIds
              .where((id) => id != itemVersionId)
              .toList(),
        );
        changed = true;
      }
    }
    return changed;
  }

  /// Index of the stage holding [itemVersionId], or null when unassigned.
  int? stageIndexOfItem(String itemVersionId) {
    for (var i = 0; i < _stages.length; i++) {
      if (_stages[i].itemVersionIds.contains(itemVersionId)) return i;
    }
    return null;
  }

  /// Item versions selected in the editor that no stage holds yet.
  List<TemplateEditorItem> get unassignedItems => [
    for (final item in _items)
      if (stageIndexOfItem(item.itemVersionId) == null) item,
  ];

  void _reindexStages() {
    for (var i = 0; i < _stages.length; i++) {
      _stages[i] = _stages[i].copyWith(sortOrder: i);
    }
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
