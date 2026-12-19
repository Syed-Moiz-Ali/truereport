import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../checklist/checklist_chrome.dart';
import '../checklist/checklist_status.dart';
import '../localization/translation_row_badge.dart';
import 'master_item_error_messages.dart';

/// Checklist items index (`/checklist/items?q=&category=&status=`) built from
/// Control Room primitives inside [PtShell].
class MasterLibraryScreen extends ConsumerStatefulWidget {
  const MasterLibraryScreen({
    super.key,
    this.embedded = false,
    this.initialQuery = '',
    this.initialCategory = '',
    this.initialStatus = '',
  });

  final bool embedded;
  final String initialQuery;
  final String initialCategory;
  final String initialStatus;

  @override
  ConsumerState<MasterLibraryScreen> createState() =>
      _MasterLibraryScreenState();
}

class _MasterLibraryScreenState extends ConsumerState<MasterLibraryScreen> {
  late final TextEditingController _searchController;
  Timer? _debounce;
  late String _search;
  late String _categoryId;
  late String _status;
  final Set<String> _duplicating = <String>{};

  @override
  void initState() {
    super.initState();
    _search = widget.initialQuery;
    _categoryId = widget.initialCategory;
    _status = widget.initialStatus.trim().toUpperCase();
    _searchController = TextEditingController(text: _search);
  }

  @override
  void didUpdateWidget(covariant MasterLibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery != _search) {
      _search = widget.initialQuery;
      _searchController.text = _search;
    }
    if (widget.initialCategory != oldWidget.initialCategory &&
        widget.initialCategory != _categoryId) {
      _categoryId = widget.initialCategory;
    }
    final nextStatus = widget.initialStatus.trim().toUpperCase();
    if (nextStatus != oldWidget.initialStatus.trim().toUpperCase() &&
        nextStatus != _status) {
      _status = nextStatus;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _syncUrl() {
    final params = <String, String>{
      if (_search.trim().isNotEmpty) 'q': _search.trim(),
      if (_categoryId.isNotEmpty) 'category': _categoryId,
      if (_status.isNotEmpty) 'status': _status,
    };
    final target = Uri(
      path: '/checklist/items',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
    try {
      context.replace(target);
    } catch (_) {}
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() => _search = value);
      _syncUrl();
    });
  }

  void _setCategory(String categoryId) {
    setState(() => _categoryId = categoryId);
    _syncUrl();
  }

  void _setStatus(String status) {
    setState(() => _status = status.trim().toUpperCase());
    _syncUrl();
  }

  void _clearFilters() {
    _debounce?.cancel();
    setState(() {
      _searchController.clear();
      _search = '';
      _categoryId = '';
      _status = '';
    });
    _syncUrl();
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  Future<void> _duplicate(PlatformItem item) async {
    if (_duplicating.contains(item.id)) return;
    setState(() => _duplicating.add(item.id));
    final strings = ref.read(uiStringsProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final detail = await ref
          .read(platformConfigActionsProvider)
          .duplicateItem(item.id);
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: PtPalette.accent,
            content: Text(strings(PlatformAdminKeys.toastItemCreated)),
          ),
        );
      _navigate('/checklist/items/${detail.item.id}/edit');
    } catch (error) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: PtPalette.danger,
            content: Text(itemCreateFailureMessage(strings, error)),
          ),
        );
    } finally {
      if (mounted) setState(() => _duplicating.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final categories =
        ref.watch(categoriesProvider).asData?.value ??
        const <PlatformCategory>[];
    final statusCatalog =
        ref.watch(statusesProvider('checklist')).value ??
        const <ReferenceRecord>[];
    final query = ItemQuery(
      search: _search.trim(),
      categoryId: _categoryId,
      status: _status,
    );
    final itemsAsync = ref.watch(itemsProvider(query));
    final hasFilters =
        _search.trim().isNotEmpty ||
        _categoryId.isNotEmpty ||
        _status.isNotEmpty;

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final bottomPad = isDesktop ? 32.0 : 96.0;

    final subtitle = itemsAsync.maybeWhen(
      data: (items) => _itemsSubtitle(strings, items),
      orElse: () => '',
    );

    final statusCodes = <String>[
      for (final rec in [
        ...statusCatalog,
      ]..sort((a, b) => a.order.compareTo(b.order)))
        rec.code.toUpperCase(),
    ];

    final categoryById = <String, PlatformCategory>{
      for (final c in categories) c.id: c,
    };
    final languageCode = Localizations.localeOf(context).languageCode;

    final content = SingleChildScrollView(
      padding: context.ptGutterInsets.add(
        EdgeInsets.only(top: 24, bottom: bottomPad),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChecklistPageHeader(
            title: strings(PlatformAdminKeys.tabChecklistItems),
            subtitle: subtitle,
            primaryAction: isDesktop
                ? PtButton(
                    key: const Key('checklist-items-new-btn'),
                    label: strings(PlatformAdminKeys.buttonItemAdd),
                    icon: Icons.add_rounded,
                    onPressed: () => _navigate('/checklist/items/new'),
                  )
                : null,
          ),
          const SizedBox(height: 16),
          const ChecklistTabBar(currentRoute: '/checklist/items'),
          const SizedBox(height: 16),
          _ItemsToolbar(
            strings: strings,
            searchController: _searchController,
            search: _search,
            categories: categories,
            categoryId: _categoryId,
            languageCode: languageCode,
            statusCodes: statusCodes,
            statusCatalog: statusCatalog,
            statusFilter: _status,
            onSearchChanged: _onSearchChanged,
            onClearSearch: () {
              _debounce?.cancel();
              _searchController.clear();
              setState(() => _search = '');
              _syncUrl();
            },
            onCategoryChanged: _setCategory,
            onStatusChanged: _setStatus,
          ),
          const SizedBox(height: 16),
          itemsAsync.when(
            loading: () => const _ItemsLoadingView(),
            error: (_, _) => PtError(
              key: const Key('checklist-items-error'),
              message: strings(CommonKeys.stateError),
              retryLabel: strings(CommonKeys.buttonRetry),
              onRetry: () => ref.invalidate(itemsProvider),
            ),
            data: (items) {
              if (items.isEmpty) {
                if (hasFilters) {
                  return PtEmpty(
                    key: const Key('checklist-items-no-results'),
                    icon: Icons.search_off_rounded,
                    title: strings(
                      PlatformAdminKeys.checklistItemsEmptyFilteredTitle,
                    ),
                    message: strings(
                      PlatformAdminKeys.checklistItemsEmptyFilteredBody,
                    ),
                    action: PtButton(
                      key: const Key('checklist-items-clear-filters-btn'),
                      label: strings(PlatformAdminKeys.buttonClearFilters),
                      variant: PtButtonVariant.tonal,
                      onPressed: _clearFilters,
                    ),
                  );
                }
                return PtEmpty(
                  key: const Key('checklist-items-empty'),
                  icon: Icons.checklist_rounded,
                  title: strings(
                    PlatformAdminKeys.checklistItemsEmptyInitialTitle,
                  ),
                  message: strings(
                    PlatformAdminKeys.checklistItemsEmptyInitialBody,
                  ),
                  action: isDesktop
                      ? PtButton(
                          key: const Key('checklist-items-empty-new-btn'),
                          label: strings(PlatformAdminKeys.buttonItemAdd),
                          icon: Icons.add_rounded,
                          onPressed: () => _navigate('/checklist/items/new'),
                        )
                      : null,
                );
              }

              if (isDesktop) {
                return _ItemsDesktopTable(
                  items: items,
                  strings: strings,
                  categoryById: categoryById,
                  languageCode: languageCode,
                  statusCatalog: statusCatalog,
                  duplicating: _duplicating,
                  onDuplicate: _duplicate,
                  onOpen: (item) =>
                      _navigate('/checklist/items/${item.id}/edit'),
                );
              }

              return _ItemsPhoneList(
                items: items,
                strings: strings,
                categoryById: categoryById,
                languageCode: languageCode,
                statusCatalog: statusCatalog,
                duplicating: _duplicating,
                onDuplicate: _duplicate,
                onOpen: (item) => _navigate('/checklist/items/${item.id}/edit'),
              );
            },
          ),
        ],
      ),
    );

    if (widget.embedded) return content;
    return PtPageFrame(
      floatingAction: isDesktop
          ? null
          : PtFloatingAction(
              key: const Key('checklist-items-new-btn'),
              label: strings(PlatformAdminKeys.buttonItemAdd),
              icon: Icons.add_rounded,
              onPressed: () => _navigate('/checklist/items/new'),
            ),
      child: content,
    );
  }
}

class _ItemsToolbar extends ConsumerWidget {
  const _ItemsToolbar({
    required this.strings,
    required this.searchController,
    required this.search,
    required this.categories,
    required this.categoryId,
    required this.languageCode,
    required this.statusCodes,
    required this.statusCatalog,
    required this.statusFilter,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onCategoryChanged,
    required this.onStatusChanged,
  });

  final UiStrings strings;
  final TextEditingController searchController;
  final String search;
  final List<PlatformCategory> categories;
  final String categoryId;
  final String languageCode;
  final List<String> statusCodes;
  final List<ReferenceRecord> statusCatalog;
  final String statusFilter;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<String> onStatusChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.phone;

    final searchField = SizedBox(
      height: 48,
      child: TextField(
        key: const Key('checklist-items-search'),
        controller: searchController,
        onChanged: onSearchChanged,
        style: type.body,
        decoration: InputDecoration(
          hintText: strings(CommonKeys.filterSearch),
          hintStyle: type.body.copyWith(color: PtPalette.muted),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: PtPalette.muted,
          ),
          suffixIcon: search.isNotEmpty
              ? PtIconButton(
                  icon: Icons.close_rounded,
                  semanticLabel: strings(PlatformAdminKeys.buttonClearFilters),
                  onPressed: onClearSearch,
                )
              : null,
          filled: true,
          fillColor: PtPalette.card,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(PtShape.field),
            borderSide: const BorderSide(color: PtPalette.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(PtShape.field),
            borderSide: const BorderSide(color: PtPalette.focus, width: 2),
          ),
        ),
      ),
    );

    final selectedCat = categories.any((c) => c.id == categoryId)
        ? categoryId
        : '';

    final categorySelect = SizedBox(
      height: 48,
      child: DropdownButtonFormField<String>(
        key: const Key('checklist-items-category-select'),
        initialValue: selectedCat,
        isExpanded: true,
        style: type.body,
        decoration: InputDecoration(
          filled: true,
          fillColor: PtPalette.card,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(PtShape.field),
            borderSide: const BorderSide(color: PtPalette.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(PtShape.field),
            borderSide: const BorderSide(color: PtPalette.focus, width: 2),
          ),
        ),
        items: [
          DropdownMenuItem<String>(
            value: '',
            child: Text(
              strings(PlatformAdminKeys.filterAllCategories),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          for (final category in categories)
            DropdownMenuItem<String>(
              value: category.id,
              child: Text(
                category.nameFor(languageCode),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (value) => onCategoryChanged(value ?? ''),
      ),
    );

    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _FilterChipPill(
          key: const Key('checklist-items-status-ALL'),
          label: strings(CommonKeys.filterAll),
          selected: statusFilter.isEmpty,
          onTap: () => onStatusChanged(''),
        ),
        for (final code in statusCodes)
          _FilterChipPill(
            key: Key('checklist-items-status-$code'),
            label:
                referenceStatusLabelFrom(
                  strings,
                  referenceRecordForStatus(statusCatalog, code),
                ) ??
                checklistStatusLabel(ref, code),
            selected: statusFilter == code,
            onTap: () => onStatusChanged(code),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isWide)
          Row(
            children: [
              Expanded(flex: 3, child: searchField),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: categorySelect),
            ],
          )
        else ...[
          searchField,
          const SizedBox(height: 10),
          categorySelect,
        ],
        const SizedBox(height: 12),
        chips,
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Material(
      color: selected ? PtPalette.accentSoft : PtPalette.card,
      borderRadius: BorderRadius.circular(PtShape.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PtShape.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PtShape.pill),
            border: Border.all(
              color: selected ? PtPalette.accent : PtPalette.border,
            ),
          ),
          child: Text(
            label,
            style: type.meta.copyWith(
              color: selected ? PtPalette.accent : PtPalette.ink,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemsDesktopTable extends StatelessWidget {
  const _ItemsDesktopTable({
    required this.items,
    required this.strings,
    required this.categoryById,
    required this.languageCode,
    required this.statusCatalog,
    required this.duplicating,
    required this.onDuplicate,
    required this.onOpen,
  });

  final List<PlatformItem> items;
  final UiStrings strings;
  final Map<String, PlatformCategory> categoryById;
  final String languageCode;
  final List<ReferenceRecord> statusCatalog;
  final Set<String> duplicating;
  final ValueChanged<PlatformItem> onDuplicate;
  final ValueChanged<PlatformItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSurface(
      key: const Key('checklist-items-table'),
      tone: PtSurfaceTone.table,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            color: PtPalette.sunken,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 20,
              vertical: 12,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    strings(PlatformAdminKeys.checklistColItem),
                    style: type.micro,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Text(
                    strings(PlatformAdminKeys.checklistColCategory),
                    style: type.micro,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Text(
                    strings(PlatformAdminKeys.workshopsColStatus),
                    style: type.micro,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: Text(
                    strings(PlatformAdminKeys.checklistColVersion),
                    style: type.micro,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Text(
                    strings(PlatformAdminKeys.checklistColUnitTool),
                    style: type.micro,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Text(
                    strings(PlatformAdminKeys.checklistColSafety),
                    style: type.micro,
                  ),
                ),
                const SizedBox(width: _rowActionsWidth),
              ],
            ),
          ),
          for (final item in items) ...[
            const Divider(height: 1, thickness: 1, color: PtPalette.border),
            _ItemDesktopRow(
              item: item,
              strings: strings,
              categoryName: _categoryName(item, categoryById, languageCode),
              statusCatalog: statusCatalog,
              duplicating: duplicating.contains(item.id),
              onDuplicate: () => onDuplicate(item),
              onTap: () => onOpen(item),
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemDesktopRow extends ConsumerWidget {
  const _ItemDesktopRow({
    required this.item,
    required this.strings,
    required this.categoryName,
    required this.statusCatalog,
    required this.duplicating,
    required this.onDuplicate,
    required this.onTap,
  });

  final PlatformItem item;
  final UiStrings strings;
  final String categoryName;
  final List<ReferenceRecord> statusCatalog;
  final bool duplicating;
  final VoidCallback onDuplicate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final statusRecord = referenceRecordForStatus(statusCatalog, item.status);
    final statusLabel =
        referenceStatusLabelFrom(strings, statusRecord) ??
        checklistStatusLabel(ref, item.status);
    final statusTone = ptToneFromString(statusRecord?.tone);
    final unitTool = _unitToolLabel(item);

    return InkWell(
      key: Key('checklist-item-row-${item.id}'),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: PtRow.desktop),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 20,
            vertical: 10,
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.labelFor(
                        Localizations.localeOf(context).languageCode,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.cardTitle,
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        item.code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.micro,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TranslationRowBadge(
                      strings: strings,
                      translations: item.translations,
                      fields: const <String>[
                        'label',
                        'instruction',
                        'standardSpec',
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Text(
                  categoryName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.meta,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: PtPill(label: statusLabel, tone: statusTone),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: Text(_versionLabel(item), style: type.number),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Text(
                  unitTool,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.meta,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: item.safetyCritical
                    ? Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: PtPill(
                            label: strings(
                              PlatformAdminKeys.badgeSafetyCritical,
                            ),
                            tone: PtTone.warning,
                          ),
                        ),
                      )
                    : Text(_emptyDash, style: type.meta),
              ),
              SizedBox(
                width: _rowActionsWidth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    PtIconButton(
                      key: Key('checklist-item-duplicate-${item.id}'),
                      icon: Icons.copy_all_rounded,
                      semanticLabel: strings(
                        PlatformAdminKeys.buttonTemplateDuplicate,
                      ),
                      onPressed: duplicating ? null : onDuplicate,
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: PtPalette.muted,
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

const double _rowActionsWidth = 72;

class _ItemsPhoneList extends StatelessWidget {
  const _ItemsPhoneList({
    required this.items,
    required this.strings,
    required this.categoryById,
    required this.languageCode,
    required this.statusCatalog,
    required this.duplicating,
    required this.onDuplicate,
    required this.onOpen,
  });

  final List<PlatformItem> items;
  final UiStrings strings;
  final Map<String, PlatformCategory> categoryById;
  final String languageCode;
  final List<ReferenceRecord> statusCatalog;
  final Set<String> duplicating;
  final ValueChanged<PlatformItem> onDuplicate;
  final ValueChanged<PlatformItem> onOpen;

  @override
  Widget build(BuildContext context) {
    return PtSurface(
      key: const Key('checklist-items-phone-list'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 1, color: PtPalette.border),
            _ItemPhoneRow(
              item: items[i],
              strings: strings,
              categoryName: _categoryName(items[i], categoryById, languageCode),
              statusCatalog: statusCatalog,
              duplicating: duplicating.contains(items[i].id),
              onDuplicate: () => onDuplicate(items[i]),
              onTap: () => onOpen(items[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemPhoneRow extends ConsumerWidget {
  const _ItemPhoneRow({
    required this.item,
    required this.strings,
    required this.categoryName,
    required this.statusCatalog,
    required this.duplicating,
    required this.onDuplicate,
    required this.onTap,
  });

  final PlatformItem item;
  final UiStrings strings;
  final String categoryName;
  final List<ReferenceRecord> statusCatalog;
  final bool duplicating;
  final VoidCallback onDuplicate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final statusRecord = referenceRecordForStatus(statusCatalog, item.status);
    final statusLabel =
        referenceStatusLabelFrom(strings, statusRecord) ??
        checklistStatusLabel(ref, item.status);
    final statusTone = ptToneFromString(statusRecord?.tone);

    return InkWell(
      key: Key('checklist-item-row-${item.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.labelFor(
                          Localizations.localeOf(context).languageCode,
                        ),
                        style: type.cardTitle,
                      ),
                      const SizedBox(height: 2),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          item.code,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.micro,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                PtIconButton(
                  key: Key('checklist-item-duplicate-${item.id}'),
                  icon: Icons.copy_all_rounded,
                  semanticLabel: strings(
                    PlatformAdminKeys.buttonTemplateDuplicate,
                  ),
                  onPressed: duplicating ? null : onDuplicate,
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: PtPalette.muted,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(categoryName, style: type.meta),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PtPill(label: statusLabel, tone: statusTone),
                PtPill(label: 'v${item.currentVersion}', showDot: false),
                if (item.isTenantOwned)
                  PtPill(
                    key: Key('item-tenant-${item.code}'),
                    label: strings(PlatformAdminKeys.activityEntityWorkshop),
                    tone: PtTone.info,
                    showDot: false,
                  ),
                TranslationRowBadge(
                  strings: strings,
                  translations: item.translations,
                  fields: const <String>[
                    'label',
                    'instruction',
                    'standardSpec',
                  ],
                ),
                if (item.safetyCritical)
                  PtPill(
                    label: strings(PlatformAdminKeys.badgeSafetyCritical),
                    tone: PtTone.warning,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemsLoadingView extends StatelessWidget {
  const _ItemsLoadingView();

  @override
  Widget build(BuildContext context) {
    return const PtSurface(
      key: Key('checklist-items-loading'),
      padding: EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PtSkeleton(height: 24),
          SizedBox(height: 14),
          PtSkeleton(height: 24),
          SizedBox(height: 14),
          PtSkeleton(height: 24),
          SizedBox(height: 14),
          PtSkeleton(height: 24),
        ],
      ),
    );
  }
}

const String _emptyDash = '—';

String _versionLabel(PlatformItem item) => 'v${item.currentVersion}';

String _categoryName(
  PlatformItem item,
  Map<String, PlatformCategory> categoryById,
  String languageCode,
) {
  final cat = categoryById[item.categoryId];
  if (cat != null) return cat.nameFor(languageCode);
  return item.categoryLabelEn.isNotEmpty ? item.categoryLabelEn : '—';
}

String _unitToolLabel(PlatformItem item) {
  final parts = <String>[
    if (item.measurementUnit.trim().isNotEmpty) item.measurementUnit.trim(),
    if (item.sensorTool.trim().isNotEmpty) item.sensorTool.trim(),
  ];
  return parts.isEmpty ? '—' : parts.join(' · ');
}

String _itemsSubtitle(UiStrings strings, List<PlatformItem> items) {
  final total = items.length;
  final published = items
      .where((i) => i.status.toUpperCase() == 'PUBLISHED')
      .length;
  final drafts = items.where((i) => i.status.toUpperCase() == 'DRAFT').length;

  final totalLabel = strings(
    total == 1
        ? PlatformAdminKeys.checklistItemsCountOne
        : PlatformAdminKeys.checklistItemsCountMany,
    {'count': '$total'},
  );
  final pubLabel = strings(
    published == 1
        ? PlatformAdminKeys.checklistPublishedOne
        : PlatformAdminKeys.checklistPublishedMany,
    {'count': '$published'},
  );
  final draftLabel = strings(
    drafts == 1
        ? PlatformAdminKeys.checklistDraftOne
        : PlatformAdminKeys.checklistDraftMany,
    {'count': '$drafts'},
  );
  return '$totalLabel · $pubLabel · $draftLabel';
}
