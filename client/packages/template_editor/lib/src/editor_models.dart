import 'package:flutter/foundation.dart';

/// One category row inside the template editor, in editor order.
///
/// [included] is the platform editor's category inclusion flag; the workshop
/// editor derives inclusion from the selected items and ignores it.
@immutable
class TemplateEditorCategory {
  const TemplateEditorCategory({
    required this.categoryId,
    required this.code,
    required this.name,
    this.included = true,
    this.sortOrder = 0,
  });

  final String categoryId;
  final String code;
  final String name;
  final bool included;

  /// Server sort order, used by the version view. Editor order is the list
  /// order held by [TemplateEditorController].
  final int sortOrder;

  TemplateEditorCategory copyWith({bool? included}) => TemplateEditorCategory(
    categoryId: categoryId,
    code: code,
    name: name,
    included: included ?? this.included,
    sortOrder: sortOrder,
  );

  @override
  bool operator ==(Object other) =>
      other is TemplateEditorCategory &&
      other.categoryId == categoryId &&
      other.code == code &&
      other.name == name &&
      other.included == included &&
      other.sortOrder == sortOrder;

  @override
  int get hashCode => Object.hash(categoryId, code, name, included, sortOrder);
}

/// One checklist item held in the template editor, in editor order.
@immutable
class TemplateEditorItem {
  const TemplateEditorItem({
    required this.itemVersionId,
    required this.categoryId,
    required this.code,
    required this.label,
    this.categoryLabel = '',
    this.versionNo = 0,
  });

  /// Master item version id pinned into the template.
  final String itemVersionId;
  final String categoryId;

  /// Stable item code.
  final String code;
  final String label;

  /// Category display name, kept for version grouping fallbacks.
  final String categoryLabel;
  final int versionNo;

  @override
  bool operator ==(Object other) =>
      other is TemplateEditorItem &&
      other.itemVersionId == itemVersionId &&
      other.categoryId == categoryId &&
      other.code == code &&
      other.label == label &&
      other.categoryLabel == categoryLabel &&
      other.versionNo == versionNo;

  @override
  int get hashCode => Object.hash(
    itemVersionId,
    categoryId,
    code,
    label,
    categoryLabel,
    versionNo,
  );
}

/// A catalog entry the user can add to the template.
@immutable
class TemplateEditorItemOption {
  const TemplateEditorItemOption({
    required this.itemId,
    required this.categoryId,
    required this.code,
    required this.label,
    this.versionId,
    this.hasPublishedVersion = true,
  });

  /// Master item id (not a version id).
  final String itemId;
  final String categoryId;
  final String code;
  final String label;

  /// Published item version id when the catalog already knows it.
  final String? versionId;

  /// False when the item has no published version yet.
  final bool hasPublishedVersion;
}

/// A category section in the read-only version view.
@immutable
class TemplateEditorCategoryGroup<T> {
  const TemplateEditorCategoryGroup({
    required this.categoryId,
    required this.name,
    required this.items,
  });

  final String categoryId;
  final String name;
  final List<T> items;
}
