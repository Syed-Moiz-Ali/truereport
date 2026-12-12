import 'package:core/core.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/templates/template_builder_panes.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/shared/translation_issue_dialog.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_clock.dart';

enum _BuilderSegment { categories, checklist, selected }

/// Bench Template Builder — renders inside [WorkshopAdminShell] at
/// `/workshop/templates/new` and `/workshop/templates/:id`.
class TemplateBuilderPage extends ConsumerStatefulWidget {
  const TemplateBuilderPage({
    this.templateId,
    this.autoDraft = false,
    super.key,
  });

  final String? templateId;
  final bool autoDraft;

  @override
  ConsumerState<TemplateBuilderPage> createState() =>
      _TemplateBuilderPageState();
}

class _TemplateBuilderPageState extends ConsumerState<TemplateBuilderPage> {
  final _formKey = GlobalKey<FormState>();
  final _versionsKey = GlobalKey();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _search = TextEditingController();

  String? _activeTemplateId;
  String _serviceType = standardServiceTypes.first;
  String _vehicleType = standardVehicleTypes.first;
  String _focusedCategoryId = '';
  _BuilderSegment _segment = _BuilderSegment.checklist;

  final List<BuilderCategoryEntry> _categories = <BuilderCategoryEntry>[];
  final List<BuilderSelectedItem> _selected = <BuilderSelectedItem>[];

  bool _initialized = false;
  bool _categoriesInitialized = false;
  bool _busy = false;
  bool _autoDraftTried = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _activeTemplateId = widget.templateId;
  }

  @override
  void didUpdateWidget(TemplateBuilderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.templateId != widget.templateId) {
      _activeTemplateId = widget.templateId;
      _initialized = false;
      _categoriesInitialized = false;
      _autoDraftTried = false;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _search.dispose();
    super.dispose();
  }

  void _back() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    GoRouter.maybeOf(context)?.go('/workshop/templates');
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isPhone = width < WsBreakpoints.phone;

    final templateId = _activeTemplateId;
    final detailAsync = templateId == null
        ? null
        : ref.watch(templateDetailProvider(templateId));
    final categoriesAsync = ref.watch(workshopCategoriesProvider);
    final itemsAsync = ref.watch(publishedItemsProvider('\u0001'));
    final templateStatuses =
        ref.watch(statusesProvider('template')).value ??
        const <ReferenceRecord>[];

    if ((detailAsync?.isLoading ?? false) ||
        categoriesAsync.isLoading ||
        (itemsAsync.isLoading && (itemsAsync.value?.isEmpty ?? true))) {
      return Material(
        type: MaterialType.transparency,
        child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: context.gutter.add(
              const EdgeInsetsDirectional.symmetric(vertical: 24),
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                key: const Key('template-builder-loading'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BuilderHeader(
                    title: templateId == null
                        ? t(WorkshopAdminKeys.templateBuilderNew)
                        : t(WorkshopAdminKeys.templateBuilder),
                    template: null,
                    templateStatuses: templateStatuses,
                    primaryLabel: null,
                    onPrimary: null,
                    busy: false,
                    showPrimaryInHeader: !isPhone,
                    onBack: _back,
                    overflowItems: const <PopupMenuEntry<String>>[],
                    onOverflowSelected: (_) {},
                  ),
                  const SizedBox(height: 20),
                  const WsSkeleton(lines: 4),
                  const SizedBox(height: 16),
                  const WsSkeleton(lines: 6),
                ],
              ),
            ),
          ),
        ],
      ),
      );
    }

    if ((detailAsync?.hasError ?? false) ||
        categoriesAsync.hasError ||
        itemsAsync.hasError) {
      return Material(
        type: MaterialType.transparency,
        child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: context.gutter.add(
              const EdgeInsetsDirectional.symmetric(vertical: 24),
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BuilderHeader(
                    title: t(WorkshopAdminKeys.templateBuilder),
                    template: null,
                    templateStatuses: templateStatuses,
                    primaryLabel: null,
                    onPrimary: null,
                    busy: false,
                    showPrimaryInHeader: !isPhone,
                    onBack: _back,
                    overflowItems: const <PopupMenuEntry<String>>[],
                    onOverflowSelected: (_) {},
                  ),
                  const SizedBox(height: 20),
                  WsError(
                    message: t(WorkshopAdminKeys.genericError),
                    retryLabel: t(WorkshopAdminKeys.retryAction),
                    onRetry: () {
                      if (templateId != null) {
                        ref.invalidate(templateDetailProvider(templateId));
                      }
                      ref.invalidate(workshopCategoriesProvider);
                      ref.invalidate(publishedItemsProvider('\u0001'));
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      );
    }

    final template = detailAsync?.value;
    final catalogCategories = categoriesAsync.value ?? const <Category>[];
    final catalogItems = itemsAsync.value ?? const <PublishedItem>[];

    if (template != null) {
      _hydrateTemplate(template);
      if (widget.autoDraft &&
          !template.isPlatform &&
          template.draft == null &&
          template.status != 'RETIRED' &&
          !_autoDraftTried) {
        _autoDraftTried = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _createDraft();
        });
      }
    }
    _hydrateCategories(template, catalogCategories);

    final isNew = template == null;
    final isPlatform = template?.isPlatform ?? false;
    final isRetired = template?.status == 'RETIRED';
    final editable = isNew || (template.draft != null && !isPlatform && !isRetired);
    final title = isNew
        ? t(WorkshopAdminKeys.templateBuilderNew)
        : template.name;

    final String? primaryLabel;
    final VoidCallback? onPrimary;
    if (isNew) {
      primaryLabel = t(WorkshopAdminKeys.templateBuilderCreate);
      onPrimary = _busy ? null : _saveDraftWithFeedback;
    } else if (editable) {
      primaryLabel = t(WorkshopAdminKeys.templateBuilderSaveDraft);
      onPrimary = _busy ? null : _saveDraftWithFeedback;
    } else if (!isPlatform && !isRetired && template.draft == null) {
      primaryLabel = t(WorkshopAdminKeys.createDraft);
      onPrimary = _busy ? null : _createDraft;
    } else {
      primaryLabel = null;
      onPrimary = null;
    }

    final overflowItems = _buildOverflowItems(
      t,
      template: template,
      isPlatform: isPlatform,
      isRetired: isRetired,
      editable: editable,
    );

    final content = CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.gutter.add(
            EdgeInsetsDirectional.only(
              top: 24,
              bottom: isPhone && primaryLabel != null ? 96 : 32,
            ),
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BuilderHeader(
                  title: title,
                  template: template,
                  templateStatuses: templateStatuses,
                  primaryLabel: primaryLabel,
                  onPrimary: onPrimary,
                  busy: _busy,
                  showPrimaryInHeader: !isPhone,
                  onBack: _back,
                  overflowItems: overflowItems,
                  onOverflowSelected: (action) =>
                      _handleOverflow(action, template),
                ),
                const SizedBox(height: 16),
                if (template != null && isPlatform) ...[
                  WsBanner(
                    key: const Key('template-builder-platform-banner'),
                    message: t(WorkshopAdminKeys.templateBuilderReadOnly),
                    tone: WsTone.info,
                    actionLabel: t(WorkshopAdminKeys.tmplDuplicate),
                    onAction: _busy ? null : _clone,
                  ),
                  const SizedBox(height: 16),
                ] else if (template != null && isRetired) ...[
                  WsBanner(
                    key: const Key('template-builder-retired-banner'),
                    message: referenceStatusText(
                      templateStatuses,
                      'RETIRED',
                      strings: t,
                    ),
                    tone: WsTone.warning,
                  ),
                  const SizedBox(height: 16),
                ] else if (template != null && template.draft == null) ...[
                  WsBanner(
                    key: const Key('template-builder-readonly-banner'),
                    message: t(WorkshopAdminKeys.readOnlyVersion),
                    tone: WsTone.info,
                    actionLabel: t(WorkshopAdminKeys.createDraft),
                    onAction: _busy ? null : _createDraft,
                  ),
                  const SizedBox(height: 16),
                ],
                _metadataCard(context, t: t, editable: editable),
                const SizedBox(height: 16),
                _workspace(
                  context,
                  t: t,
                  width: width,
                  editable: editable,
                  catalogItems: catalogItems,
                ),
                if (template != null && template.versions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _versionsCard(
                    context,
                    key: _versionsKey,
                    t: t,
                    template: template,
                    templateStatuses: templateStatuses,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );

    if (isPhone && primaryLabel != null) {
      return Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            content,
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 16),
                decoration: const BoxDecoration(
                  color: WsPalette.card,
                  border: Border(top: BorderSide(color: WsPalette.border)),
                ),
                child: WsButton(
                  key: const Key('builder-sticky-primary'),
                  label: primaryLabel,
                  onPressed: onPrimary,
                  loading: _busy,
                  expand: true,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Material(type: MaterialType.transparency, child: content);
  }

  List<PopupMenuEntry<String>> _buildOverflowItems(
    UiStrings t, {
    required TemplateDetail? template,
    required bool isPlatform,
    required bool isRetired,
    required bool editable,
  }) {
    final items = <PopupMenuEntry<String>>[];
    if (editable) {
      items.add(
        PopupMenuItem<String>(
          value: 'publish',
          enabled: !_busy && _selected.isNotEmpty,
          child: Text(t(WorkshopAdminKeys.publishTemplate)),
        ),
      );
    }
    if (template != null) {
      final previewVersionId =
          template.draft?.id ?? template.currentPublishedVersionId;
      if (previewVersionId != null) {
        items.add(
          PopupMenuItem<String>(
            value: 'preview',
            child: Text(t(WorkshopAdminKeys.preview)),
          ),
        );
      }
      items.add(
        PopupMenuItem<String>(
          value: 'clone',
          enabled: !_busy,
          child: Text(t(WorkshopAdminKeys.tmplDuplicate)),
        ),
      );
      if (template.versions.isNotEmpty) {
        items.add(
          PopupMenuItem<String>(
            value: 'versions',
            child: Text(t(WorkshopAdminKeys.templateBuilderVersions)),
          ),
        );
      }
      if (!isPlatform && !isRetired) {
        items.add(
          PopupMenuItem<String>(
            value: 'retire',
            enabled: !_busy,
            child: Text(
              t(WorkshopAdminKeys.retire),
              style: const TextStyle(color: WsPalette.danger),
            ),
          ),
        );
      }
    }
    return items;
  }

  void _handleOverflow(String action, TemplateDetail? template) {
    switch (action) {
      case 'publish':
        _confirmAndPublish();
      case 'preview':
        final versionId =
            template?.draft?.id ?? template?.currentPublishedVersionId;
        if (template != null && versionId != null) {
          _openVersion(template.id, versionId);
        }
      case 'clone':
        _clone();
      case 'versions':
        final ctx = _versionsKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 220),
          );
        }
      case 'retire':
        _retire();
    }
  }

  Widget _metadataCard(
    BuildContext context, {
    required UiStrings t,
    required bool editable,
  }) {
    final serviceOptions = <String>[
      ...standardServiceTypes,
      if (_serviceType.isNotEmpty &&
          !standardServiceTypes.contains(_serviceType))
        _serviceType,
    ];
    final vehicleOptions = <String>[
      ...standardVehicleTypes,
      if (_vehicleType.isNotEmpty &&
          !standardVehicleTypes.contains(_vehicleType))
        _vehicleType,
    ];

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: WsSurface(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 720;
            final nameField = IgnorePointer(
              ignoring: !editable,
              child: Opacity(
                opacity: editable ? 1.0 : 0.65,
                child: WsField(
                  key: const Key('template-builder-name'),
                  controller: _name,
                  label: '${t(WorkshopAdminKeys.templateName)} *',
                  hintText: t(WorkshopAdminKeys.templateName),
                  errorText: _nameError,
                  onChanged: (_) {
                    if (_nameError != null && _name.text.trim().isNotEmpty) {
                      setState(() => _nameError = null);
                    }
                  },
                ),
              ),
            );
            final serviceField = _BuilderDropdownField(
              fieldKey: const Key('template-builder-service-type'),
              label: t(WorkshopAdminKeys.serviceType),
              value: serviceOptions.contains(_serviceType)
                  ? _serviceType
                  : serviceOptions.first,
              options: serviceOptions,
              enabled: editable,
              onChanged: (v) {
                if (v != null) setState(() => _serviceType = v);
              },
            );
            final vehicleField = _BuilderDropdownField(
              fieldKey: const Key('template-builder-vehicle-type'),
              label: t(WorkshopAdminKeys.vehicleType),
              value: vehicleOptions.contains(_vehicleType)
                  ? _vehicleType
                  : vehicleOptions.first,
              options: vehicleOptions,
              enabled: editable,
              onChanged: (v) {
                if (v != null) setState(() => _vehicleType = v);
              },
            );
            final descField = IgnorePointer(
              ignoring: !editable,
              child: Opacity(
                opacity: editable ? 1.0 : 0.65,
                child: WsField(
                  key: const Key('template-builder-description'),
                  controller: _description,
                  label: t(WorkshopAdminKeys.templateDescription),
                  hintText: t(WorkshopAdminKeys.templateDescription),
                ),
              ),
            );

            if (wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: nameField),
                      const SizedBox(width: 14),
                      Expanded(flex: 3, child: serviceField),
                      const SizedBox(width: 14),
                      Expanded(flex: 3, child: vehicleField),
                    ],
                  ),
                  const SizedBox(height: 12),
                  descField,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                nameField,
                const SizedBox(height: 12),
                serviceField,
                const SizedBox(height: 12),
                vehicleField,
                const SizedBox(height: 12),
                descField,
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _workspace(
    BuildContext context, {
    required UiStrings t,
    required double width,
    required bool editable,
    required List<PublishedItem> catalogItems,
  }) {
    final selectedCounts = <String, int>{};
    for (final item in _selected) {
      selectedCounts[item.categoryId] =
          (selectedCounts[item.categoryId] ?? 0) + 1;
    }
    final totalCounts = <String, int>{};
    for (final item in catalogItems) {
      totalCounts[item.categoryId] = (totalCounts[item.categoryId] ?? 0) + 1;
    }

    final activeCategory = _categories.cast<BuilderCategoryEntry?>().firstWhere(
      (c) => c!.categoryId == _focusedCategoryId,
      orElse: () => _categories.isEmpty ? null : _categories.first,
    );
    final effectiveCategoryId = activeCategory?.categoryId ?? '';
    final categoryItems = catalogItems
        .where((item) => item.categoryId == effectiveCategoryId)
        .toList(growable: false);
    final selectedIds = _selected.map((e) => e.masterItemVersionId).toSet();
    final query = _search.text.trim().toLowerCase();
    final filteredItems = categoryItems.where((item) {
      if (query.isEmpty) return true;
      return item.labelEn.toLowerCase().contains(query) ||
          item.labelAr.toLowerCase().contains(query) ||
          item.stableCode.toLowerCase().contains(query);
    }).toList(growable: false);

    final categoriesPane = BuilderCategoriesPane(
      categories: _categories,
      focusedCategoryId: effectiveCategoryId,
      selectedCounts: selectedCounts,
      totalCounts: totalCounts,
      editable: editable,
      onSelectCategory: (id) => setState(() {
        _focusedCategoryId = id;
        if (width < 1024) {
          _segment = _BuilderSegment.checklist;
        }
      }),
      onMoveCategory: _moveCategory,
      onSelectAllCategory: (id) => _selectAllInCategory(
        id,
        catalogItems.where((i) => i.categoryId == id).toList(growable: false),
      ),
      onClearCategory: _clearCategory,
    );

    final itemsPane = BuilderItemsPane(
      activeCategory: activeCategory,
      categoryItems: categoryItems,
      filteredItems: filteredItems,
      selectedIds: selectedIds,
      searchController: _search,
      editable: editable,
      onSearchChanged: () => setState(() {}),
      onToggleItem: _toggleItem,
      onSelectAll: () =>
          _selectAllInCategory(effectiveCategoryId, categoryItems),
      onClearCategory: () => _clearCategory(effectiveCategoryId),
    );

    final selectedPane = BuilderSelectedPane(
      selected: _selected,
      editable: editable,
      onMoveItem: _moveItem,
      onRemoveItem: _removeSelectedItem,
    );

    // Desktop >= 1200: three panes inside one surface.
    if (width >= 1200) {
      return WsSurface(
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 240, child: categoriesPane),
              const VerticalDivider(width: 1, color: WsPalette.border),
              Expanded(child: itemsPane),
              const VerticalDivider(width: 1, color: WsPalette.border),
              SizedBox(width: 300, child: selectedPane),
            ],
          ),
        ),
      );
    }

    // 1024-1199: compact categories dropdown above Items, Selected below Items.
    if (width >= 1024) {
      return WsSurface(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_categories.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.all(16),
                child: _CompactCategorySelector(
                  categories: _categories,
                  focusedCategoryId: effectiveCategoryId,
                  selectedCounts: selectedCounts,
                  totalCounts: totalCounts,
                  editable: editable,
                  onChanged: (id) {
                    if (id != null) setState(() => _focusedCategoryId = id);
                  },
                  onMoveUp: () {
                    final idx = _categories.indexWhere(
                      (c) => c.categoryId == effectiveCategoryId,
                    );
                    if (idx > 0) _moveCategory(idx, -1);
                  },
                  onMoveDown: () {
                    final idx = _categories.indexWhere(
                      (c) => c.categoryId == effectiveCategoryId,
                    );
                    if (idx >= 0 && idx < _categories.length - 1) {
                      _moveCategory(idx, 1);
                    }
                  },
                ),
              ),
              const Divider(height: 1, color: WsPalette.border),
            ],
            itemsPane,
            const Divider(height: 1, color: WsPalette.border),
            selectedPane,
          ],
        ),
      );
    }

    // < 1024 (phone / tablet): WsSegmented workspace inside one surface.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: WsSegmented<_BuilderSegment>(
              key: const Key('builder-segmented'),
              value: _segment,
              options: [
                WsSegmentOption(
                  value: _BuilderSegment.categories,
                  label: t(WorkshopAdminKeys.templateBuilderCategories),
                ),
                WsSegmentOption(
                  value: _BuilderSegment.checklist,
                  label: t(WorkshopAdminKeys.templateBuilderChecklist),
                ),
                WsSegmentOption(
                  value: _BuilderSegment.selected,
                  label:
                      '${t(WorkshopAdminKeys.templateBuilderSelected)} '
                      '(${wsLtr('${_selected.length}')})',
                ),
              ],
              onChanged: (value) => setState(() => _segment = value),
            ),
          ),
        ),
        const SizedBox(height: 12),
        WsSurface(
          padding: EdgeInsets.zero,
          child: switch (_segment) {
            _BuilderSegment.categories => categoriesPane,
            _BuilderSegment.checklist => itemsPane,
            _BuilderSegment.selected => selectedPane,
          },
        ),
      ],
    );
  }

  Widget _versionsCard(
    BuildContext context, {
    required Key key,
    required UiStrings t,
    required TemplateDetail template,
    required List<ReferenceRecord> templateStatuses,
  }) {
    final type = context.wsType;
    return WsSurface(
      key: key,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 12),
            child: WsSectionHeader(
              title: t(WorkshopAdminKeys.templateBuilderVersions),
            ),
          ),
          const Divider(height: 1, color: WsPalette.border),
          for (var i = 0; i < template.versions.length; i++)
            _VersionSummaryRow(
              version: template.versions[i],
              isCurrentPublished:
                  template.versions[i].id == template.currentPublishedVersionId,
              templateStatuses: templateStatuses,
              showDivider: i > 0,
              onOpen: () => _openVersion(template.id, template.versions[i].id),
              type: type,
              t: t,
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Hydration, selection & ordering
  // ---------------------------------------------------------------------------

  void _hydrateTemplate(TemplateDetail template) {
    if (_initialized) return;
    _initialized = true;
    _name.text = template.name;
    _description.text = template.description ?? '';
    _serviceType = template.serviceType.isNotEmpty
        ? template.serviceType
        : standardServiceTypes.first;
    _vehicleType = (template.vehicleType ?? '').isNotEmpty
        ? template.vehicleType!
        : standardVehicleTypes.first;
    _selected
      ..clear()
      ..addAll(
        (template.draft?.items ?? const <TemplateItemView>[]).map(
          BuilderSelectedItem.fromView,
        ),
      );
  }

  void _hydrateCategories(
    TemplateDetail? template,
    List<Category> catalogCategories,
  ) {
    if (_categoriesInitialized) return;
    _categoriesInitialized = true;
    final draftCats =
        template?.draft?.categories ?? const <TemplateCategoryView>[];
    final byId = {for (final c in draftCats) c.categoryId: c};
    final ordered = <BuilderCategoryEntry>[
      for (final c in draftCats)
        BuilderCategoryEntry(
          categoryId: c.categoryId,
          code: c.categoryCode,
          name: c.name.isNotEmpty ? c.name : c.categoryCode,
        ),
      for (final c in catalogCategories)
        if (!byId.containsKey(c.id))
          BuilderCategoryEntry(
            categoryId: c.id,
            code: c.slug,
            name: c.labelEn.isNotEmpty ? c.labelEn : c.slug,
          ),
    ];
    _categories
      ..clear()
      ..addAll(ordered);
    if (_focusedCategoryId.isEmpty && _categories.isNotEmpty) {
      _focusedCategoryId = _categories.first.categoryId;
    }
    _sortSelectedByCategories();
  }

  void _sortSelectedByCategories() {
    if (_categories.isEmpty) return;
    final catOrder = {
      for (var i = 0; i < _categories.length; i++) _categories[i].categoryId: i,
    };
    final indexed = _selected.asMap().entries.toList();
    indexed.sort((a, b) {
      final orderA = catOrder[a.value.categoryId] ?? 999999;
      final orderB = catOrder[b.value.categoryId] ?? 999999;
      if (orderA != orderB) return orderA.compareTo(orderB);
      return a.key.compareTo(b.key);
    });
    _selected
      ..clear()
      ..addAll(indexed.map((e) => e.value));
  }

  void _toggleItem(PublishedItem item, bool checked) {
    setState(() {
      if (checked) {
        if (!_selected.any((s) => s.masterItemVersionId == item.versionId)) {
          _selected.add(BuilderSelectedItem.fromPublished(item));
          _sortSelectedByCategories();
        }
      } else {
        _selected.removeWhere((s) => s.masterItemVersionId == item.versionId);
      }
    });
  }

  void _selectAllInCategory(String categoryId, List<PublishedItem> items) {
    setState(() {
      for (final item in items) {
        if (!_selected.any((s) => s.masterItemVersionId == item.versionId)) {
          _selected.add(BuilderSelectedItem.fromPublished(item));
        }
      }
      _sortSelectedByCategories();
    });
  }

  void _clearCategory(String categoryId) {
    setState(() {
      _selected.removeWhere((s) => s.categoryId == categoryId);
    });
  }

  void _moveCategory(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _categories.length) return;
    setState(() {
      final entry = _categories.removeAt(index);
      _categories.insert(target, entry);
      _sortSelectedByCategories();
    });
  }

  void _moveItem(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _selected.length) return;
    if (_selected[target].categoryId != _selected[index].categoryId) return;
    setState(() {
      final entry = _selected.removeAt(index);
      _selected.insert(target, entry);
    });
  }

  void _removeSelectedItem(String versionId) {
    setState(() {
      _selected.removeWhere((s) => s.masterItemVersionId == versionId);
    });
  }

  // ---------------------------------------------------------------------------
  // API actions
  // ---------------------------------------------------------------------------

  Future<({String id, bool created})> _ensureCreatedAndSaveDraft() async {
    final api = ref.read(adminApiProvider);
    var id = _activeTemplateId;
    var wasCreated = false;
    if (id == null) {
      final created = await api.createTemplate(
        name: _name.text.trim(),
        description: _description.text.trim(),
        serviceType: _serviceType,
        vehicleType: _vehicleType,
      );
      id = created.id;
      _activeTemplateId = id;
      wasCreated = true;
    }

    final selectedCats = _selected.map((s) => s.categoryId).toSet();
    await api.saveTemplateDraft(
      id: id,
      name: _name.text.trim(),
      description: _description.text.trim(),
      serviceType: _serviceType,
      vehicleType: _vehicleType,
      categories: _categories
          .asMap()
          .entries
          .map(
            (entry) => TemplateCategoryDraft(
              categoryId: entry.value.categoryId,
              sortOrder: entry.key,
              included: selectedCats.contains(entry.value.categoryId),
            ),
          )
          .toList(growable: false),
      items: _selected
          .asMap()
          .entries
          .map(
            (entry) => TemplateItemDraft(
              masterItemVersionId: entry.value.masterItemVersionId,
              sortOrder: entry.key,
            ),
          )
          .toList(growable: false),
    );
    ref.invalidate(templateDetailProvider(id));
    ref.invalidate(templatesProvider);
    _initialized = false;
    _categoriesInitialized = false;
    return (id: id, created: wasCreated);
  }

  bool _validateMetadata(UiStrings t) {
    final validForm = _formKey.currentState?.validate() ?? true;
    final nameEmpty = _name.text.trim().isEmpty;
    setState(() {
      _nameError = nameEmpty ? t(WorkshopAdminKeys.requiredField) : null;
    });
    return validForm && !nameEmpty;
  }

  Future<void> _saveDraftWithFeedback() async {
    if (_busy) return;
    final t = UiStrings.of(context);
    if (!_validateMetadata(t)) return;
    setState(() => _busy = true);
    try {
      final result = await _ensureCreatedAndSaveDraft();
      if (!mounted) return;
      _notify(t(WorkshopAdminKeys.contentSaved));
      if (result.created) {
        GoRouter.maybeOf(context)?.go('/workshop/templates/${result.id}');
      }
    } on Object {
      if (mounted) _notify(t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAndPublish() async {
    if (_busy) return;
    final t = UiStrings.of(context);
    if (!_validateMetadata(t)) return;
    if (_selected.isEmpty) {
      _notify(t(WorkshopAdminKeys.templateBuilderNoItems));
      return;
    }
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => WsSheet(
        title: t(WorkshopAdminKeys.publishTemplate),
        body: Text(
          t(WorkshopAdminKeys.templateBuilderPublishConfirm),
          style: context.wsType.body.copyWith(color: WsPalette.ink),
        ),
        actions: Row(
          children: [
            Expanded(
              child: WsButton(
                label: t(WorkshopAdminKeys.cancel),
                variant: WsButtonVariant.tonal,
                onPressed: () => Navigator.of(sheetCtx).pop(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WsButton(
                key: const Key('builder-publish-confirm-btn'),
                label: t(WorkshopAdminKeys.publishTemplate),
                onPressed: () => Navigator.of(sheetCtx).pop(true),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await _publish();
  }

  Future<void> _publish() async {
    final t = UiStrings.of(context);
    setState(() => _busy = true);
    try {
      final result = await _ensureCreatedAndSaveDraft();
      await ref.read(adminApiProvider).publishTemplate(result.id);
      ref.invalidate(templateDetailProvider(result.id));
      ref.invalidate(templatesProvider);
      _initialized = false;
      _categoriesInitialized = false;
      if (!mounted) return;
      _notify(t(WorkshopAdminKeys.templatePublished));
      if (result.created) {
        GoRouter.maybeOf(context)?.go('/workshop/templates/${result.id}');
      }
    } on Object catch (error) {
      if (!mounted) return;
      if (error is AppFailure && error.code == 'TRANSLATION_REVIEW_REQUIRED') {
        setState(() => _busy = false);
        await showTranslationIssuesDialog(context, error);
        return;
      }
      _notify(t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createDraft() async {
    final id = _activeTemplateId;
    if (id == null || _busy) return;
    final t = UiStrings.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(adminApiProvider).createTemplateDraft(id);
      ref.invalidate(templateDetailProvider(id));
      _initialized = false;
      _categoriesInitialized = false;
    } on Object {
      if (mounted) _notify(t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clone() async {
    final id = _activeTemplateId;
    if (id == null || _busy) return;
    final t = UiStrings.of(context);
    setState(() => _busy = true);
    try {
      final cloned = await ref.read(adminApiProvider).cloneTemplate(id);
      ref.invalidate(templatesProvider);
      if (!mounted) return;
      GoRouter.maybeOf(
        context,
      )?.go('/workshop/templates/${cloned.id}?autoDraft=true');
    } on Object {
      if (mounted) _notify(t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retire() async {
    final id = _activeTemplateId;
    if (id == null || _busy) return;
    final t = UiStrings.of(context);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => WsSheet(
        title: t(WorkshopAdminKeys.retire),
        body: Text(
          t(WorkshopAdminKeys.confirm),
          style: context.wsType.body.copyWith(color: WsPalette.ink),
        ),
        actions: Row(
          children: [
            Expanded(
              child: WsButton(
                label: t(WorkshopAdminKeys.cancel),
                variant: WsButtonVariant.tonal,
                onPressed: () => Navigator.of(sheetCtx).pop(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WsButton(
                key: const Key('builder-retire-confirm-btn'),
                label: t(WorkshopAdminKeys.retire),
                variant: WsButtonVariant.danger,
                onPressed: () => Navigator.of(sheetCtx).pop(true),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(adminApiProvider).retireTemplate(id);
      ref.invalidate(templatesProvider);
      ref.invalidate(templateDetailProvider(id));
      _initialized = false;
      _categoriesInitialized = false;
    } on Object {
      if (mounted) _notify(t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openVersion(String templateId, String versionId) {
    GoRouter.maybeOf(
      context,
    )?.go('/workshop/templates/$templateId/versions/$versionId');
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: WsPalette.ink,
        ),
      );
  }
}

class _BuilderHeader extends StatelessWidget {
  const _BuilderHeader({
    required this.title,
    required this.template,
    required this.templateStatuses,
    required this.primaryLabel,
    required this.onPrimary,
    required this.busy,
    required this.showPrimaryInHeader,
    required this.onBack,
    required this.overflowItems,
    required this.onOverflowSelected,
  });

  final String title;
  final TemplateDetail? template;
  final List<ReferenceRecord> templateStatuses;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final bool busy;
  final bool showPrimaryInHeader;
  final VoidCallback onBack;
  final List<PopupMenuEntry<String>> overflowItems;
  final ValueChanged<String> onOverflowSelected;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final versionNo =
        template?.draft?.versionNo ?? template?.versions.firstOrNull?.versionNo;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WsIconButton(
          key: const Key('builder-back'),
          icon: isRtl ? Icons.arrow_forward : Icons.arrow_back,
          semanticLabel: t(WorkshopAdminKeys.commonBack),
          onPressed: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: type.page.copyWith(color: WsPalette.ink),
              ),
              if (template != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    WsPill(
                      label: template!.isPlatform
                          ? t(WorkshopAdminKeys.templatesScopePlatform)
                          : t(WorkshopAdminKeys.templatesScopeWorkshop),
                      tone: template!.isPlatform ? WsTone.info : WsTone.neutral,
                    ),
                    WsPill(
                      label: _resolveStatus(
                        t,
                        templateStatuses,
                        template!.status,
                      ).label,
                      tone: _resolveStatus(
                        t,
                        templateStatuses,
                        template!.status,
                      ).tone,
                    ),
                    if (versionNo != null)
                      WsPill(
                        label: wsLtr('v$versionNo'),
                        tone: WsTone.neutral,
                        showDot: false,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (overflowItems.isNotEmpty) ...[
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            key: const Key('builder-overflow'),
            icon: const Icon(Icons.more_horiz, color: WsPalette.ink),
            tooltip: MaterialLocalizations.of(context).showMenuTooltip,
            onSelected: onOverflowSelected,
            itemBuilder: (_) => overflowItems,
          ),
        ],
        if (showPrimaryInHeader && primaryLabel != null) ...[
          const SizedBox(width: 8),
          WsButton(
            key: const Key('builder-primary'),
            label: primaryLabel!,
            onPressed: onPrimary,
            loading: busy,
          ),
        ],
      ],
    );
  }
}

class _BuilderDropdownField extends StatelessWidget {
  const _BuilderDropdownField({
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.options,
    required this.enabled,
    required this.onChanged,
  });

  final Key fieldKey;
  final String label;
  final String value;
  final List<String> options;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: type.meta.copyWith(
            color: WsPalette.muted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          key: fieldKey,
          initialValue: value,
          isExpanded: true,
          onChanged: enabled ? onChanged : null,
          decoration: InputDecoration(
            filled: true,
            fillColor: enabled ? WsPalette.card : WsPalette.sunken,
            contentPadding: const EdgeInsetsDirectional.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(WsShape.control),
              borderSide: const BorderSide(color: WsPalette.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(WsShape.control),
              borderSide: const BorderSide(color: WsPalette.border),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(WsShape.control),
              borderSide: const BorderSide(color: WsPalette.border),
            ),
          ),
          items: [
            for (final opt in options)
              DropdownMenuItem<String>(
                value: opt,
                child: Text(
                  humanizeReferenceCode(opt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.body.copyWith(color: WsPalette.ink),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CompactCategorySelector extends StatelessWidget {
  const _CompactCategorySelector({
    required this.categories,
    required this.focusedCategoryId,
    required this.selectedCounts,
    required this.totalCounts,
    required this.editable,
    required this.onChanged,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final List<BuilderCategoryEntry> categories;
  final String focusedCategoryId;
  final Map<String, int> selectedCounts;
  final Map<String, int> totalCounts;
  final bool editable;
  final ValueChanged<String?> onChanged;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final idx = categories.indexWhere((c) => c.categoryId == focusedCategoryId);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: const Key('builder-compact-category-select'),
            initialValue: focusedCategoryId,
            isExpanded: true,
            onChanged: onChanged,
            decoration: InputDecoration(
              labelText: t(WorkshopAdminKeys.templateBuilderCategories),
              filled: true,
              fillColor: WsPalette.card,
              contentPadding: const EdgeInsetsDirectional.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(WsShape.control),
                borderSide: const BorderSide(color: WsPalette.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(WsShape.control),
                borderSide: const BorderSide(color: WsPalette.border),
              ),
            ),
            items: [
              for (final c in categories)
                DropdownMenuItem<String>(
                  value: c.categoryId,
                  child: Text(
                    '${c.name} (${wsLtr('${selectedCounts[c.categoryId] ?? 0}/${totalCounts[c.categoryId] ?? 0}')})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        if (editable) ...[
          const SizedBox(width: 8),
          WsIconButton(
            icon: Icons.arrow_upward_rounded,
            semanticLabel: t(WorkshopAdminKeys.moveUp),
            onPressed: idx > 0 ? onMoveUp : null,
          ),
          const SizedBox(width: 4),
          WsIconButton(
            icon: Icons.arrow_downward_rounded,
            semanticLabel: t(WorkshopAdminKeys.moveDown),
            onPressed: idx >= 0 && idx < categories.length - 1
                ? onMoveDown
                : null,
          ),
        ],
      ],
    );
  }
}

class _VersionSummaryRow extends StatelessWidget {
  const _VersionSummaryRow({
    required this.version,
    required this.isCurrentPublished,
    required this.templateStatuses,
    required this.showDivider,
    required this.onOpen,
    required this.type,
    required this.t,
  });

  final TemplateVersionSummary version;
  final bool isCurrentPublished;
  final List<ReferenceRecord> templateStatuses;
  final bool showDivider;
  final VoidCallback onOpen;
  final WsType type;
  final UiStrings t;

  @override
  Widget build(BuildContext context) {
    final publishedWall = version.publishedAt.isEmpty
        ? null
        : WorkshopClock.wallTime(version.publishedAt);
    final publishedFormatted = wsYmmmDate(context, publishedWall);
    final publishedRelative = publishedWall == null
        ? ''
        : wsRelativeTime(
            publishedWall,
            minutes: t(WorkshopAdminKeys.dashAgoMinutes),
            hours: t(WorkshopAdminKeys.dashAgoHours),
            days: t(WorkshopAdminKeys.dashAgoDays),
          );
    final itemCountLabel = (version.itemCount == 1
            ? t(WorkshopAdminKeys.templatesItemOne)
            : t(WorkshopAdminKeys.templatesItemMany))
        .replaceAll('{count}', wsLtr('${version.itemCount}'));
    final statusBadge = _resolveStatus(t, templateStatuses, version.status);

    return WsRowTile(
      key: Key('builder-version-${version.id}'),
      showDivider: showDivider,
      onTap: onOpen,
      title: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            wsLtr('v${version.versionNo}'),
            style: type.cardTitle.copyWith(color: WsPalette.ink),
          ),
          WsPill(label: statusBadge.label, tone: statusBadge.tone),
          if (isCurrentPublished)
            WsPill(
              label: t(WorkshopAdminKeys.templatesVersionCurrent),
              tone: WsTone.success,
              showDot: false,
            ),
        ],
      ),
      subtitle: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            itemCountLabel,
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          if (publishedFormatted.isNotEmpty)
            Tooltip(
              message: publishedRelative,
              child: Text(
                wsLtr(publishedFormatted),
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
            ),
        ],
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: WsPalette.muted,
      ),
    );
  }
}

({String label, WsTone tone}) _resolveStatus(
  UiStrings t,
  List<ReferenceRecord> records,
  String code,
) {
  final record = referenceRecordFor(records, code);
  if (record != null) {
    final label =
        referenceLabelFor(record, strings: t) ??
        humanizeReferenceCode(record.code);
    return (label: label, tone: wsToneFromString(record.tone));
  }
  return (label: humanizeReferenceCode(code), tone: WsTone.neutral);
}
