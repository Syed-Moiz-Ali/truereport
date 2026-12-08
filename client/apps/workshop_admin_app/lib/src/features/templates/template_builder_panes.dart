import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Mutable category entry ordered inside the template builder.
class BuilderCategoryEntry {
  const BuilderCategoryEntry({
    required this.categoryId,
    required this.code,
    required this.name,
  });

  final String categoryId;
  final String code;
  final String name;
}

/// Ordered checklist item held in the template builder state.
class BuilderSelectedItem {
  const BuilderSelectedItem({
    required this.masterItemVersionId,
    required this.categoryId,
    required this.categoryLabel,
    required this.label,
    required this.versionNo,
    required this.stableCode,
  });

  final String masterItemVersionId;
  final String categoryId;
  final String categoryLabel;
  final String label;
  final int versionNo;
  final String stableCode;

  factory BuilderSelectedItem.fromView(TemplateItemView item) =>
      BuilderSelectedItem(
        masterItemVersionId: item.masterItemVersionId,
        categoryId: item.categoryId,
        categoryLabel: item.categoryLabel,
        label: item.label,
        versionNo: item.versionNo,
        stableCode: item.stableCode,
      );

  factory BuilderSelectedItem.fromPublished(PublishedItem item) {
    final en = item.version.translation('en');
    final resolvedLabel = en.label.isNotEmpty ? en.label : item.labelEn;
    return BuilderSelectedItem(
      masterItemVersionId: item.versionId,
      categoryId: item.categoryId,
      categoryLabel: item.categoryLabelEn,
      label: resolvedLabel,
      versionNo: item.version.versionNo,
      stableCode: item.stableCode,
    );
  }
}

/// Formats an item's evidence requirement without exposing raw backend enums.
String formatBuilderEvidence(
  UiStrings t,
  String evidenceRequirement,
  int minPhotos,
) {
  switch (evidenceRequirement.trim().toUpperCase()) {
    case 'REQUIRED':
    case 'PHOTO':
      return minPhotos > 0
          ? t(
              WorkshopAdminKeys.templatesRequirementMinPhotos,
            ).replaceAll('{count}', wsLtr('$minPhotos'))
          : t(WorkshopAdminKeys.templatesRequirementRequired);
    case 'OPTIONAL':
      return t(WorkshopAdminKeys.templatesRequirementOptional);
    case 'NONE':
    case '':
      return t(WorkshopAdminKeys.templatesRequirementOptional);
    default:
      return humanizeReferenceCode(evidenceRequirement);
  }
}

/// Categories pane: selectable categories with selected/total counts,
/// per-category select-all/clear, and reorder controls.
class BuilderCategoriesPane extends StatelessWidget {
  const BuilderCategoriesPane({
    required this.categories,
    required this.focusedCategoryId,
    required this.selectedCounts,
    required this.totalCounts,
    required this.editable,
    required this.onSelectCategory,
    required this.onMoveCategory,
    required this.onSelectAllCategory,
    required this.onClearCategory,
    super.key,
  });

  final List<BuilderCategoryEntry> categories;
  final String focusedCategoryId;
  final Map<String, int> selectedCounts;
  final Map<String, int> totalCounts;
  final bool editable;
  final ValueChanged<String> onSelectCategory;
  final void Function(int index, int delta) onMoveCategory;
  final ValueChanged<String> onSelectAllCategory;
  final ValueChanged<String> onClearCategory;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final activeCats = categories
        .where((c) => (selectedCounts[c.categoryId] ?? 0) > 0)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(WorkshopAdminKeys.templateBuilderCategories),
                style: type.cardTitle.copyWith(color: WsPalette.ink),
              ),
              const SizedBox(height: 2),
              Text(
                t(WorkshopAdminKeys.templatesSelectedOf)
                    .replaceAll('{selected}', wsLtr('$activeCats'))
                    .replaceAll('{total}', wsLtr('${categories.length}')),
                style: type.meta.copyWith(
                  color: WsPalette.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: WsPalette.border),
        if (categories.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: WsEmpty(title: t(WorkshopAdminKeys.templateBuilderNoItems)),
          )
        else
          for (var i = 0; i < categories.length; i++)
            _CategoryRow(
              category: categories[i],
              index: i,
              count: categories.length,
              selectedCount: selectedCounts[categories[i].categoryId] ?? 0,
              totalCount: totalCounts[categories[i].categoryId] ?? 0,
              focused: categories[i].categoryId == focusedCategoryId,
              editable: editable,
              onTap: () => onSelectCategory(categories[i].categoryId),
              onMoveUp: i == 0 ? null : () => onMoveCategory(i, -1),
              onMoveDown:
                  i == categories.length - 1 ? null : () => onMoveCategory(i, 1),
              onSelectAll: () => onSelectAllCategory(categories[i].categoryId),
              onClear: () => onClearCategory(categories[i].categoryId),
            ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.index,
    required this.count,
    required this.selectedCount,
    required this.totalCount,
    required this.focused,
    required this.editable,
    required this.onTap,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onSelectAll,
    required this.onClear,
  });

  final BuilderCategoryEntry category;
  final int index;
  final int count;
  final int selectedCount;
  final int totalCount;
  final bool focused;
  final bool editable;
  final VoidCallback onTap;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onSelectAll;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final hasItems = selectedCount > 0;

    return Material(
      color: focused ? WsPalette.accentSoft : Colors.transparent,
      child: InkWell(
        key: Key('builder-category-${category.categoryId}'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: WsPalette.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.meta.copyWith(
                        fontSize: 13,
                        color: focused ? WsPalette.accent : WsPalette.ink,
                        fontWeight: focused || hasItems
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      wsLtr('$selectedCount/$totalCount'),
                      style: type.meta.copyWith(
                        fontSize: 11.5,
                        color: hasItems ? WsPalette.accent : WsPalette.muted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (editable) ...[
                if (totalCount > 0 && selectedCount < totalCount)
                  IconButton(
                    key: Key('builder-cat-select-all-${category.categoryId}'),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.done_all_rounded,
                      size: 16,
                      color: WsPalette.muted,
                    ),
                    tooltip: MaterialLocalizations.of(context).selectAllButtonLabel,
                    onPressed: onSelectAll,
                  )
                else if (selectedCount > 0)
                  IconButton(
                    key: Key('builder-cat-clear-${category.categoryId}'),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.clear_rounded,
                      size: 16,
                      color: WsPalette.muted,
                    ),
                    tooltip: t(WorkshopAdminKeys.technicianClear),
                    onPressed: onClear,
                  ),
                IconButton(
                  key: Key('builder-cat-up-${category.categoryId}'),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.arrow_upward_rounded,
                    size: 15,
                    color: onMoveUp == null ? WsPalette.border : WsPalette.muted,
                  ),
                  tooltip: t(WorkshopAdminKeys.moveUp),
                  onPressed: onMoveUp,
                ),
                IconButton(
                  key: Key('builder-cat-down-${category.categoryId}'),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.arrow_downward_rounded,
                    size: 15,
                    color:
                        onMoveDown == null ? WsPalette.border : WsPalette.muted,
                  ),
                  tooltip: t(WorkshopAdminKeys.moveDown),
                  onPressed: onMoveDown,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Items pane: client-side search + checkbox selection for the focused category.
class BuilderItemsPane extends StatelessWidget {
  const BuilderItemsPane({
    required this.activeCategory,
    required this.categoryItems,
    required this.filteredItems,
    required this.selectedIds,
    required this.searchController,
    required this.editable,
    required this.onSearchChanged,
    required this.onToggleItem,
    required this.onSelectAll,
    required this.onClearCategory,
    super.key,
  });

  final BuilderCategoryEntry? activeCategory;
  final List<PublishedItem> categoryItems;
  final List<PublishedItem> filteredItems;
  final Set<String> selectedIds;
  final TextEditingController searchController;
  final bool editable;
  final VoidCallback onSearchChanged;
  final void Function(PublishedItem item, bool checked) onToggleItem;
  final VoidCallback onSelectAll;
  final VoidCallback onClearCategory;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final selectedInCat = categoryItems
        .where((i) => selectedIds.contains(i.versionId))
        .length;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activeCategory?.name ??
                        t(WorkshopAdminKeys.templateBuilderChecklist),
                    style: type.cardTitle.copyWith(color: WsPalette.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    wsLtr('$selectedInCat/${categoryItems.length}'),
                    style: type.meta.copyWith(
                      color: WsPalette.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (editable && categoryItems.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: [
                    if (selectedInCat < categoryItems.length)
                      WsButton(
                        key: const Key('builder-items-select-all'),
                        label: MaterialLocalizations.of(
                          context,
                        ).selectAllButtonLabel,
                        variant: WsButtonVariant.tonal,
                        onPressed: onSelectAll,
                      ),
                    if (selectedInCat > 0)
                      WsButton(
                        key: const Key('builder-items-clear'),
                        label: t(WorkshopAdminKeys.technicianClear),
                        variant: WsButtonVariant.ghost,
                        onPressed: onClearCategory,
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          WsField(
            key: const Key('template-checklist-search'),
            controller: searchController,
            label: t(WorkshopAdminKeys.searchItems),
            hintText: t(WorkshopAdminKeys.searchItems),
            suffixIcon: const Icon(Icons.search_rounded, size: 18),
            onChanged: (_) => onSearchChanged(),
          ),
          const SizedBox(height: 12),
          if (categoryItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: WsEmpty(title: t(WorkshopAdminKeys.noItems)),
            )
          else if (filteredItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: WsEmpty(title: t(WorkshopAdminKeys.noResults)),
            )
          else
            for (var i = 0; i < filteredItems.length; i++)
              _ItemRow(
                item: filteredItems[i],
                checked: selectedIds.contains(filteredItems[i].versionId),
                editable: editable,
                first: i == 0,
                onToggle: (v) => onToggleItem(filteredItems[i], v),
              ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.checked,
    required this.editable,
    required this.first,
    required this.onToggle,
  });

  final PublishedItem item;
  final bool checked;
  final bool editable;
  final bool first;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final label = item.version.translation('en').label.isNotEmpty
        ? item.version.translation('en').label
        : item.labelEn;
    final evidenceText = formatBuilderEvidence(
      t,
      item.version.evidenceRequirement,
      item.version.minPhotos,
    );
    final resultCount = item.version.resultOptions.length;
    final resultText = (resultCount == 1
            ? t(WorkshopAdminKeys.templatesResultOne)
            : t(WorkshopAdminKeys.templatesResultMany))
        .replaceAll('{count}', wsLtr('$resultCount'));

    return Container(
      decoration: BoxDecoration(
        color: checked ? WsPalette.accentSoft.withValues(alpha: 0.35) : null,
        border: first
            ? null
            : const Border(top: BorderSide(color: WsPalette.border)),
      ),
      child: InkWell(
        key: Key('builder-item-${item.versionId}'),
        onTap: editable ? () => onToggle(!checked) : null,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 10, 8, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: checked,
                onChanged: editable ? (v) => onToggle(v ?? false) : null,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: type.body.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: WsPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          wsLtr(item.stableCode),
                          style: type.meta.copyWith(color: WsPalette.muted),
                        ),
                        WsPill(
                          label: wsLtr('v${item.version.versionNo}'),
                          tone: WsTone.neutral,
                          showDot: false,
                        ),
                        Text(
                          '$resultText · '
                          '${t(WorkshopAdminKeys.templatesEvidence)}: $evidenceText',
                          style: type.meta.copyWith(color: WsPalette.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Selected pane: ordered checklist with move up/down and remove controls.
class BuilderSelectedPane extends StatelessWidget {
  const BuilderSelectedPane({
    required this.selected,
    required this.editable,
    required this.onMoveItem,
    required this.onRemoveItem,
    super.key,
  });

  final List<BuilderSelectedItem> selected;
  final bool editable;
  final void Function(int index, int delta) onMoveItem;
  final ValueChanged<String> onRemoveItem;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t(WorkshopAdminKeys.templateBuilderSelected),
                  style: type.cardTitle.copyWith(color: WsPalette.ink),
                ),
              ),
              WsPill(
                label: wsLtr('${selected.length}'),
                tone: selected.isEmpty ? WsTone.neutral : WsTone.success,
                showDot: false,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (selected.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: WsEmpty(title: t(WorkshopAdminKeys.templateBuilderNoItems)),
            )
          else
            for (var i = 0; i < selected.length; i++)
              _SelectedRow(
                index: i,
                item: selected[i],
                canMoveUp: i > 0 &&
                    selected[i - 1].categoryId == selected[i].categoryId,
                canMoveDown: i < selected.length - 1 &&
                    selected[i + 1].categoryId == selected[i].categoryId,
                editable: editable,
                onMoveUp: () => onMoveItem(i, -1),
                onMoveDown: () => onMoveItem(i, 1),
                onRemove: () => onRemoveItem(selected[i].masterItemVersionId),
              ),
        ],
      ),
    );
  }
}

class _SelectedRow extends StatelessWidget {
  const _SelectedRow({
    required this.index,
    required this.item,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.editable,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
  });

  final int index;
  final BuilderSelectedItem item;
  final bool canMoveUp;
  final bool canMoveDown;
  final bool editable;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: index == 0
            ? null
            : const Border(top: BorderSide(color: WsPalette.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: WsPalette.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Text(
              wsLtr('${index + 1}'),
              style: type.meta.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: WsPalette.accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.meta.copyWith(
                    color: WsPalette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${wsLtr(item.stableCode)} · ${item.categoryLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.meta.copyWith(
                    fontSize: 11.5,
                    color: WsPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          if (editable) ...[
            IconButton(
              key: Key('builder-selected-up-${item.masterItemVersionId}'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.arrow_upward_rounded,
                size: 15,
                color: canMoveUp ? WsPalette.muted : WsPalette.border,
              ),
              tooltip: t(WorkshopAdminKeys.moveUp),
              onPressed: canMoveUp ? onMoveUp : null,
            ),
            IconButton(
              key: Key('builder-selected-down-${item.masterItemVersionId}'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.arrow_downward_rounded,
                size: 15,
                color: canMoveDown ? WsPalette.muted : WsPalette.border,
              ),
              tooltip: t(WorkshopAdminKeys.moveDown),
              onPressed: canMoveDown ? onMoveDown : null,
            ),
            IconButton(
              key: Key('builder-selected-remove-${item.masterItemVersionId}'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.close_rounded,
                size: 15,
                color: WsPalette.muted,
              ),
              tooltip: t(WorkshopAdminKeys.remove),
              onPressed: onRemove,
            ),
          ],
        ],
      ),
    );
  }
}
