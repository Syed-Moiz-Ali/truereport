import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/templates/template_pills.dart';
import 'package:workshop_admin_app/src/features/templates/template_selected_item.dart';
import 'package:workshop_admin_app/src/features/templates/template_version_view_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/shared/translation_issue_dialog.dart';

/// Unified single-screen template builder with category-wise checklist selection.
///
/// Replaces both the separate create screen and the multi-tab Details /
/// Sequence / Publish wizard:
/// - Pass `templateId: null` to create a brand-new workshop template directly.
/// - Pass `templateId` to view/edit an existing template, or clone a Platform template.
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
  static const String _allSelectedView = '__SELECTED__';

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _search = TextEditingController();

  String? _activeTemplateId;
  String _serviceType = standardServiceTypes.first;
  String _vehicleType = standardVehicleTypes.first;
  String _focusedCategoryId = '';

  final List<_CategoryEntry> _categories = <_CategoryEntry>[];
  final List<TemplateSelectedItem> _selected = <TemplateSelectedItem>[];

  bool _initialized = false;
  bool _categoriesInitialized = false;
  bool _busy = false;
  bool _autoDraftTried = false;

  @override
  void initState() {
    super.initState();
    _activeTemplateId = widget.templateId;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final ws = context.ws;
    final width = MediaQuery.sizeOf(context).width;

    final templateId = _activeTemplateId;
    final detailAsync = templateId == null
        ? null
        : ref.watch(templateDetailProvider(templateId));
    final categoriesAsync = ref.watch(workshopCategoriesProvider);
    final itemsAsync = ref.watch(publishedItemsProvider('\u0001'));

    if ((detailAsync?.isLoading ?? false) ||
        categoriesAsync.isLoading ||
        itemsAsync.isLoading && (itemsAsync.value?.isEmpty ?? true)) {
      return Scaffold(
        backgroundColor: WsPalette.page,
        body: SafeArea(
          child: Column(
            children: [
              _topBar(
                context,
                t: t,
                title: templateId == null
                    ? t(WorkshopAdminKeys.newTemplate)
                    : t(WorkshopAdminKeys.templateBuilder),
                template: null,
                editable: false,
              ),
              const Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(24),
                  child: WorkshopSkeleton(lines: 8, card: true),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if ((detailAsync?.hasError ?? false) ||
        categoriesAsync.hasError ||
        itemsAsync.hasError) {
      return Scaffold(
        backgroundColor: WsPalette.page,
        body: SafeArea(
          child: Column(
            children: [
              _topBar(
                context,
                t: t,
                title: t(WorkshopAdminKeys.templateBuilder),
                template: null,
                editable: false,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: ws.pagePadding(width),
                  child: WorkshopErrorState(
                    title: t(WorkshopAdminKeys.error),
                    body: t(WorkshopAdminKeys.genericError),
                    retryLabel: t(WorkshopAdminKeys.retryAction),
                    onRetry: () {
                      if (templateId != null) {
                        ref.invalidate(templateDetailProvider(templateId));
                      }
                      ref.invalidate(workshopCategoriesProvider);
                      ref.invalidate(publishedItemsProvider('\u0001'));
                    },
                  ),
                ),
              ),
            ],
          ),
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
    final editable = isNew || (template.draft != null && !isPlatform);
    final title = isNew ? t(WorkshopAdminKeys.newTemplate) : template.name;

    return Scaffold(
      backgroundColor: WsPalette.page,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _topBar(
              context,
              t: t,
              title: title,
              template: template,
              editable: editable,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: ws.pagePadding(width),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (template != null && isPlatform) ...[
                          _readOnlyBanner(
                            context,
                            t: t,
                            title: t(WorkshopAdminKeys.lockedByPlatform),
                            subtitle: t(WorkshopAdminKeys.tmplDuplicate),
                            buttonLabel: t(WorkshopAdminKeys.tmplDuplicate),
                            icon: Icons.copy_all_outlined,
                            onAction: _clone,
                          ),
                          const SizedBox(height: 14),
                        ] else if (template != null &&
                            template.draft == null &&
                            template.status != 'RETIRED') ...[
                          _readOnlyBanner(
                            context,
                            t: t,
                            title: t(WorkshopAdminKeys.readOnlyVersion),
                            subtitle: t(WorkshopAdminKeys.createDraft),
                            buttonLabel: t(WorkshopAdminKeys.createDraft),
                            icon: Icons.edit_outlined,
                            onAction: _createDraft,
                          ),
                          const SizedBox(height: 14),
                        ],
                        _metadataCard(
                          context,
                          t: t,
                          editable: editable,
                        ),
                        const SizedBox(height: 16),
                        _categoryChecklistWorkspace(
                          context,
                          t: t,
                          width: width,
                          editable: editable,
                          catalogItems: catalogItems,
                        ),
                        if (template != null &&
                            (template.versions.isNotEmpty ||
                                (!isPlatform &&
                                    template.status != 'RETIRED'))) ...[
                          const SizedBox(height: 16),
                          _versionsFooter(
                            context,
                            t: t,
                            template: template,
                          ),
                        ],
                        const SizedBox(height: 28),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar(
    BuildContext context, {
    required UiStrings t,
    required String title,
    required TemplateDetail? template,
    required bool editable,
  }) {
    final ws = context.ws;
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 700;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final isPlatform = template?.isPlatform ?? false;

    return Container(
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: ws.pageGutter(width),
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: ws.surface,
        border: BorderDirectional(bottom: BorderSide(color: ws.border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WorkshopIconButton(
                    icon: isRtl ? Icons.arrow_forward : Icons.arrow_back,
                    semanticLabel: t(WorkshopAdminKeys.commonBack),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: narrow ? width * 0.45 : 380,
                    ),
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ws.bodyStrong.copyWith(color: ws.ink, fontSize: 16),
                    ),
                  ),
                  if (template != null) ...[
                    const SizedBox(width: 10),
                    TemplateStatusPill(status: template.status),
                  ],
                  if (!narrow) ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: ws.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ws.border),
                      ),
                      child: Text(
                        t(WorkshopAdminKeys.templateItemsCount, {
                          'count': _selected.length,
                        }),
                        style: ws.meta.copyWith(
                          color: ws.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_selected.isNotEmpty)
                    TemplatePillButton(
                      label: t(WorkshopAdminKeys.preview),
                      icon: Icons.visibility_outlined,
                      variant: TemplatePillVariant.ghost,
                      compact: true,
                      onPressed: _busy ? null : _preview,
                    ),
                  if (isPlatform)
                    TemplatePillButton(
                      label: t(WorkshopAdminKeys.tmplDuplicate),
                      icon: Icons.copy_all_outlined,
                      compact: true,
                      loading: _busy,
                      onPressed: _busy ? null : _clone,
                    )
                  else if (editable) ...[
                    TemplatePillButton(
                      label: t(WorkshopAdminKeys.saveDraft),
                      icon: Icons.save_outlined,
                      variant: TemplatePillVariant.outline,
                      compact: true,
                      loading: _busy,
                      onPressed: _busy ? null : _saveDraftWithFeedback,
                    ),
                    TemplatePillButton(
                      label: t(WorkshopAdminKeys.publishTemplate),
                      icon: Icons.publish_outlined,
                      compact: true,
                      loading: _busy,
                      onPressed: _busy ? null : _publish,
                    ),
                  ] else if (template != null && template.status != 'RETIRED')
                    TemplatePillButton(
                      label: t(WorkshopAdminKeys.createDraft),
                      icon: Icons.edit_outlined,
                      compact: true,
                      loading: _busy,
                      onPressed: _busy ? null : _createDraft,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _readOnlyBanner(
    BuildContext context, {
    required UiStrings t,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required IconData icon,
    required VoidCallback onAction,
  }) {
    final ws = context.ws;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: ws.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ws.border),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 18, color: ws.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ws.bodyStrong.copyWith(color: ws.ink)),
                Text(subtitle, style: ws.meta.copyWith(color: ws.muted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          TemplatePillButton(
            label: buttonLabel,
            icon: icon,
            compact: true,
            loading: _busy,
            onPressed: _busy ? null : onAction,
          ),
        ],
      ),
    );
  }

  Widget _metadataCard(
    BuildContext context, {
    required UiStrings t,
    required bool editable,
  }) {
    final ws = context.ws;
    final serviceOptions = <String>[
      ...standardServiceTypes,
      if (_serviceType.isNotEmpty && !standardServiceTypes.contains(_serviceType))
        _serviceType,
    ];
    final vehicleOptions = <String>[
      ...standardVehicleTypes,
      if (_vehicleType.isNotEmpty && !standardVehicleTypes.contains(_vehicleType))
        _vehicleType,
    ];

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: ws.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ws.border),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 720;
            final nameField = WorkshopTextField(
              key: const Key('template-builder-name'),
              controller: _name,
              label: t(WorkshopAdminKeys.templateName),
              hint: t(WorkshopAdminKeys.templateName),
              enabled: editable,
              autofocus: _activeTemplateId == null,
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? t(WorkshopAdminKeys.requiredField)
                  : null,
            );
            final serviceField = _dropdownColumn(
              context,
              key: const Key('template-builder-service-type'),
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
            final vehicleField = _dropdownColumn(
              context,
              key: const Key('template-builder-vehicle-type'),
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
            final descField = WorkshopTextField(
              key: const Key('template-builder-description'),
              controller: _description,
              label: t(WorkshopAdminKeys.templateDescription),
              hint: t(WorkshopAdminKeys.templateDescription),
              enabled: editable,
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

  Widget _dropdownColumn(
    BuildContext context, {
    required Key key,
    required String label,
    required String value,
    required List<String> options,
    required bool enabled,
    required ValueChanged<String?> onChanged,
  }) {
    final ws = context.ws;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: ws.meta.copyWith(
            color: enabled ? ws.ink : ws.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        IgnorePointer(
          ignoring: !enabled,
          child: Opacity(
            opacity: enabled ? 1.0 : 0.6,
            child: OptionDropdown<String>(
              key: key,
              items: options,
              value: value,
              labelOf: humanizeReferenceCode,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _categoryChecklistWorkspace(
    BuildContext context, {
    required UiStrings t,
    required double width,
    required bool editable,
    required List<PublishedItem> catalogItems,
  }) {
    final wide = width >= 920;
    final categorySidebar = _categoriesSidebar(
      context,
      t: t,
      editable: editable,
      catalogItems: catalogItems,
    );
    final checklistPanel = _itemsChecklistPanel(
      context,
      t: t,
      editable: editable,
      catalogItems: catalogItems,
    );

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 300, child: categorySidebar),
          const SizedBox(width: 16),
          Expanded(child: checklistPanel),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        categorySidebar,
        const SizedBox(height: 14),
        checklistPanel,
      ],
    );
  }

  Widget _categoriesSidebar(
    BuildContext context, {
    required UiStrings t,
    required bool editable,
    required List<PublishedItem> catalogItems,
  }) {
    final ws = context.ws;
    final selectedCounts = <String, int>{};
    for (final item in _selected) {
      selectedCounts[item.categoryId] =
          (selectedCounts[item.categoryId] ?? 0) + 1;
    }
    final totalCounts = <String, int>{};
    for (final item in catalogItems) {
      totalCounts[item.categoryId] = (totalCounts[item.categoryId] ?? 0) + 1;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ws.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ws.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              children: [
                Text(
                  t(WorkshopAdminKeys.tmplStepCategories),
                  style: ws.cardTitle.copyWith(color: ws.ink),
                ),
                const Spacer(),
                Text(
                  '${_categories.where((c) => (selectedCounts[c.categoryId] ?? 0) > 0).length}/${_categories.length}',
                  style: ws.meta.copyWith(
                    color: ws.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _sidebarTile(
            context,
            selected: _focusedCategoryId == _allSelectedView,
            title: t(WorkshopAdminKeys.selectedItems),
            countLabel: '${_selected.length}',
            highlighted: _selected.isNotEmpty,
            onTap: () => setState(() => _focusedCategoryId = _allSelectedView),
          ),
          const Divider(height: 16),
          for (var i = 0; i < _categories.length; i++) ...[
            _categorySidebarRow(
              context,
              t: t,
              index: i,
              category: _categories[i],
              selectedCount: selectedCounts[_categories[i].categoryId] ?? 0,
              totalCount: totalCounts[_categories[i].categoryId] ?? 0,
              focused: _focusedCategoryId == _categories[i].categoryId,
              editable: editable,
            ),
            const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }

  Widget _sidebarTile(
    BuildContext context, {
    required bool selected,
    required String title,
    required String countLabel,
    required bool highlighted,
    required VoidCallback onTap,
  }) {
    final ws = context.ws;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? ws.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? ws.accent.withValues(alpha: 0.4)
                : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.checklist_rounded,
              size: 16,
              color: selected ? ws.accent : ws.muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ws.meta.copyWith(
                  fontSize: 13,
                  color: selected ? ws.accent : ws.ink,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: highlighted ? ws.accent : ws.canvas,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                countLabel,
                style: ws.meta.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: highlighted ? ws.onAccent : ws.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categorySidebarRow(
    BuildContext context, {
    required UiStrings t,
    required int index,
    required _CategoryEntry category,
    required int selectedCount,
    required int totalCount,
    required bool focused,
    required bool editable,
  }) {
    final ws = context.ws;
    final hasItems = selectedCount > 0;
    return InkWell(
      onTap: () => setState(() => _focusedCategoryId = category.categoryId),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 6, 8),
        decoration: BoxDecoration(
          color: focused ? ws.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: focused
                ? ws.accent.withValues(alpha: 0.4)
                : Colors.transparent,
          ),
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
                    style: ws.meta.copyWith(
                      fontSize: 13,
                      color: focused ? ws.accent : ws.ink,
                      fontWeight: focused || hasItems
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                  Text(
                    '$selectedCount / $totalCount',
                    style: ws.meta.copyWith(
                      fontSize: 11,
                      color: hasItems ? ws.accent : ws.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            if (editable) ...[
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                icon: Icon(
                  Icons.arrow_upward_rounded,
                  size: 15,
                  color: index == 0 ? ws.border : ws.muted,
                ),
                tooltip: t(WorkshopAdminKeys.moveUp),
                onPressed: index == 0 ? null : () => _moveCategory(index, -1),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                icon: Icon(
                  Icons.arrow_downward_rounded,
                  size: 15,
                  color: index == _categories.length - 1 ? ws.border : ws.muted,
                ),
                tooltip: t(WorkshopAdminKeys.moveDown),
                onPressed: index == _categories.length - 1
                    ? null
                    : () => _moveCategory(index, 1),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _itemsChecklistPanel(
    BuildContext context, {
    required UiStrings t,
    required bool editable,
    required List<PublishedItem> catalogItems,
  }) {
    final ws = context.ws;
    final query = _search.text.trim().toLowerCase();
    final isSelectedView = _focusedCategoryId == _allSelectedView;

    final activeCategory = _categories.cast<_CategoryEntry?>().firstWhere(
      (c) => c!.categoryId == _focusedCategoryId,
      orElse: () => _categories.isEmpty ? null : _categories.first,
    );

    final effectiveCategoryId = activeCategory?.categoryId ?? '';
    final categoryItems = catalogItems
        .where((item) => item.categoryId == effectiveCategoryId)
        .toList(growable: false);
    final selectedVersionIds = _selected
        .map((e) => e.masterItemVersionId)
        .toSet();

    final filteredCategoryItems = categoryItems.where((item) {
      if (query.isEmpty) return true;
      return item.labelEn.toLowerCase().contains(query) ||
          item.labelAr.toLowerCase().contains(query) ||
          item.stableCode.toLowerCase().contains(query);
    }).toList(growable: false);

    final selectedInActiveCategory = categoryItems
        .where((i) => selectedVersionIds.contains(i.versionId))
        .length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ws.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ws.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    isSelectedView
                        ? t(WorkshopAdminKeys.selectedItems)
                        : (activeCategory?.name ??
                              t(WorkshopAdminKeys.tmplStepCategories)),
                    style: ws.cardTitle.copyWith(color: ws.ink, fontSize: 17),
                  ),
                  Text(
                    isSelectedView
                        ? t(WorkshopAdminKeys.templateItemsCount, {
                            'count': _selected.length,
                          })
                        : '$selectedInActiveCategory / ${categoryItems.length} ${t(WorkshopAdminKeys.selectedItems).toLowerCase()}',
                    style: ws.meta.copyWith(color: ws.muted),
                  ),
                ],
              ),
              if (editable && !isSelectedView && categoryItems.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selectedInActiveCategory < categoryItems.length)
                      TemplatePillButton(
                        label: 'Select all',
                        icon: Icons.done_all_rounded,
                        variant: TemplatePillVariant.outline,
                        compact: true,
                        onPressed: () => _selectAllInCategory(
                          effectiveCategoryId,
                          categoryItems,
                        ),
                      ),
                    if (selectedInActiveCategory > 0) ...[
                      const SizedBox(width: 8),
                      TemplatePillButton(
                        label: 'Clear',
                        icon: Icons.clear_rounded,
                        variant: TemplatePillVariant.ghost,
                        compact: true,
                        onPressed: () => _clearCategory(effectiveCategoryId),
                      ),
                    ],
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          WorkshopSearchField(
            key: const Key('template-checklist-search'),
            controller: _search,
            hint: t(WorkshopAdminKeys.searchItems),
            semanticLabel: t(WorkshopAdminKeys.searchItems),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          if (isSelectedView)
            _selectedOrderList(context, t: t, editable: editable, query: query)
          else if (filteredCategoryItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(
                t(WorkshopAdminKeys.noResults),
                textAlign: TextAlign.center,
                style: ws.meta.copyWith(color: ws.muted),
              ),
            )
          else
            for (var i = 0; i < filteredCategoryItems.length; i++)
              _checklistItemTile(
                context,
                t: t,
                item: filteredCategoryItems[i],
                checked: selectedVersionIds.contains(
                  filteredCategoryItems[i].versionId,
                ),
                editable: editable,
                firstBorder: i == 0,
              ),
        ],
      ),
    );
  }

  Widget _checklistItemTile(
    BuildContext context, {
    required UiStrings t,
    required PublishedItem item,
    required bool checked,
    required bool editable,
    required bool firstBorder,
  }) {
    final ws = context.ws;
    final selectedIdx = _selected.indexWhere(
      (s) => s.masterItemVersionId == item.versionId,
    );
    final selectedInCat = _selected
        .where((s) => s.categoryId == item.categoryId)
        .toList(growable: false);
    final posInCat = selectedInCat.indexWhere(
      (s) => s.masterItemVersionId == item.versionId,
    );

    return Container(
      decoration: BoxDecoration(
        color: checked ? ws.accentSoft.withValues(alpha: 0.35) : null,
        border: firstBorder
            ? null
            : BorderDirectional(top: BorderSide(color: ws.border)),
      ),
      child: InkWell(
        onTap: editable ? () => _toggleItem(item, !checked) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Row(
            children: [
              Checkbox(
                value: checked,
                onChanged: editable
                    ? (val) => _toggleItem(item, val ?? false)
                    : null,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.labelEn,
                      style: ws.body.copyWith(
                        color: ws.ink,
                        fontSize: 13.5,
                        fontWeight: checked ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.stableCode} · v${item.version.versionNo}',
                      style: ws.meta.copyWith(color: ws.muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (checked && posInCat >= 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: ws.accentSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '#${posInCat + 1}',
                    style: ws.meta.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: ws.accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (editable && selectedIdx >= 0) ...[
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                    tooltip: t(WorkshopAdminKeys.moveUp),
                    onPressed: posInCat == 0
                        ? null
                        : () => _moveItem(selectedIdx, -1),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_downward_rounded, size: 16),
                    tooltip: t(WorkshopAdminKeys.moveDown),
                    onPressed: posInCat == selectedInCat.length - 1
                        ? null
                        : () => _moveItem(selectedIdx, 1),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectedOrderList(
    BuildContext context, {
    required UiStrings t,
    required bool editable,
    required String query,
  }) {
    final ws = context.ws;
    final filtered = _selected.where((item) {
      if (query.isEmpty) return true;
      return item.label.toLowerCase().contains(query) ||
          item.stableCode.toLowerCase().contains(query) ||
          item.categoryLabel.toLowerCase().contains(query);
    }).toList(growable: false);

    if (filtered.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Text(
          t(WorkshopAdminKeys.noItems),
          textAlign: TextAlign.center,
          style: ws.meta.copyWith(color: ws.muted),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < filtered.length; i++)
          Container(
            decoration: BoxDecoration(
              border: i == 0
                  ? null
                  : BorderDirectional(top: BorderSide(color: ws.border)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ws.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: ws.meta.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: ws.accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        filtered[i].label,
                        style: ws.body.copyWith(color: ws.ink, fontSize: 13.5),
                      ),
                      Text(
                        '${filtered[i].stableCode} · ${filtered[i].categoryLabel}',
                        style: ws.meta.copyWith(color: ws.muted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                if (editable)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 17),
                    tooltip: t(WorkshopAdminKeys.remove),
                    onPressed: () {
                      setState(() {
                        _selected.removeWhere(
                          (s) =>
                              s.masterItemVersionId ==
                              filtered[i].masterItemVersionId,
                        );
                      });
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _versionsFooter(
    BuildContext context, {
    required UiStrings t,
    required TemplateDetail template,
  }) {
    final ws = context.ws;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ws.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ws.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                t(WorkshopAdminKeys.versionHistory),
                style: ws.cardTitle.copyWith(color: ws.ink),
              ),
              const Spacer(),
              if (!template.isPlatform && template.status != 'RETIRED')
                TemplatePillButton(
                  label: t(WorkshopAdminKeys.retire),
                  icon: Icons.archive_outlined,
                  variant: TemplatePillVariant.danger,
                  compact: true,
                  onPressed: _busy ? null : _retire,
                ),
            ],
          ),
          if (template.versions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final version in template.versions)
                  ActionChip(
                    label: Text(
                      'v${version.versionNo} · ${version.status} (${version.itemCount})',
                    ),
                    onPressed: () => _openVersion(version.id),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // State & actions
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
          TemplateSelectedItem.fromView,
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
    final ordered = <_CategoryEntry>[
      for (final c in draftCats)
        _CategoryEntry(
          categoryId: c.categoryId,
          code: c.categoryCode,
          name: c.name.isNotEmpty ? c.name : c.categoryCode,
        ),
      for (final c in catalogCategories)
        if (!byId.containsKey(c.id))
          _CategoryEntry(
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
          _selected.add(TemplateSelectedItem.fromPublished(item));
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
          _selected.add(TemplateSelectedItem.fromPublished(item));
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

  Future<String> _ensureCreatedAndSaveDraft() async {
    final api = ref.read(adminApiProvider);
    var id = _activeTemplateId;
    if (id == null) {
      final created = await api.createTemplate(
        name: _name.text.trim(),
        description: _description.text.trim(),
        serviceType: _serviceType,
        vehicleType: _vehicleType,
      );
      id = created.id;
      _activeTemplateId = id;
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
    return id;
  }

  Future<void> _saveDraftWithFeedback() async {
    final t = UiStrings.of(context);
    if (!(_formKey.currentState?.validate() ?? true)) return;
    setState(() => _busy = true);
    try {
      await _ensureCreatedAndSaveDraft();
      if (mounted) _notify(t(WorkshopAdminKeys.contentSaved));
    } on Object {
      if (mounted) _notify(t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publish() async {
    final t = UiStrings.of(context);
    if (!(_formKey.currentState?.validate() ?? true)) return;
    if (_selected.isEmpty) {
      _notify(t(WorkshopAdminKeys.noItems));
      return;
    }
    setState(() => _busy = true);
    try {
      final id = await _ensureCreatedAndSaveDraft();
      await ref.read(adminApiProvider).publishTemplate(id);
      ref.invalidate(templateDetailProvider(id));
      ref.invalidate(templatesProvider);
      _initialized = false;
      _categoriesInitialized = false;
      if (mounted) {
        _notify(t(WorkshopAdminKeys.templatePublished));
        Navigator.of(context).pop(true);
      }
    } on Object catch (error) {
      if (!mounted) return;
      if (error is AppFailure && error.code == 'TRANSLATION_REVIEW_REQUIRED') {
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
    if (id == null) return;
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
    if (id == null) return;
    final t = UiStrings.of(context);
    setState(() => _busy = true);
    try {
      final cloned = await ref.read(adminApiProvider).cloneTemplate(id);
      ref.invalidate(templatesProvider);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              TemplateBuilderPage(templateId: cloned.id, autoDraft: true),
        ),
      );
    } on Object {
      if (mounted) _notify(t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retire() async {
    final id = _activeTemplateId;
    if (id == null) return;
    final t = UiStrings.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: t(WorkshopAdminKeys.retire),
      message: t(WorkshopAdminKeys.confirm),
      confirmLabel: t(WorkshopAdminKeys.retire),
      cancelLabel: t(WorkshopAdminKeys.cancel),
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(adminApiProvider).retireTemplate(id);
      ref.invalidate(templatesProvider);
      ref.invalidate(templateDetailProvider(id));
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (mounted) _notify(t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _preview() async {
    final t = UiStrings.of(context);
    final ws = context.ws;
    await showAppBottomSheet<void>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t(WorkshopAdminKeys.preview),
            style: ws.cardTitle.copyWith(color: ws.ink),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _selected.length; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${i + 1}'.padLeft(2, '0'),
                    style: ws.meta.copyWith(
                      color: ws.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selected[i].label,
                          style: ws.bodyStrong.copyWith(
                            fontSize: 13.5,
                            color: ws.ink,
                          ),
                        ),
                        Text(
                          _selected[i].categoryLabel,
                          style: ws.meta.copyWith(color: ws.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _openVersion(String versionId) {
    final id = _activeTemplateId;
    if (id == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TemplateVersionPage(templateId: id, versionId: versionId),
      ),
    );
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _CategoryEntry {
  const _CategoryEntry({
    required this.categoryId,
    required this.code,
    required this.name,
  });

  final String categoryId;
  final String code;
  final String name;
}
