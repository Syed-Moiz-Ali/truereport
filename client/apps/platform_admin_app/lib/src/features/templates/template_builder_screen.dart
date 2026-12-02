import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';

import '../../components/platform_shell.dart';
import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../platform_theme.dart';
import '../checklist/catalog/catalog_ui.dart';
import '../checklist/checklist_status.dart';
import '../localization/translation_issue_dialog.dart';

class TemplateBuilderScreen extends ConsumerStatefulWidget {
  const TemplateBuilderScreen({
    super.key,
    required this.templateId,
    this.initialVersionId,
  });

  final String templateId;
  final String? initialVersionId;

  @override
  ConsumerState<TemplateBuilderScreen> createState() =>
      _TemplateBuilderScreenState();
}

class _TemplateBuilderScreenState extends ConsumerState<TemplateBuilderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _itemSearchController = TextEditingController();

  String? _selectedVersionId;
  String? _hydratedTemplateId;
  String? _hydratedVersionId;
  bool _saving = false;

  /// Editable category selection/order for draft versions.
  List<_EditableCategory> _categories = <_EditableCategory>[];

  /// Editable item list for draft versions.
  List<_EditableItem> _items = <_EditableItem>[];
  final Map<String, String> _resolvedVersionIds = <String, String>{};

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _itemSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final detailAsync = ref.watch(
      masterTemplateDetailProvider(widget.templateId),
    );
    final allCategoriesAsync = ref.watch(categoriesProvider);
    final allItemsAsync = ref.watch(
      itemsProvider(const ItemQuery(status: 'PUBLISHED')),
    );

    return PlatformShell(
      currentRoute: '/checklist/templates',
      onNavigate: (route) => context.go(route),
      child: detailAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(24),
          child: CatalogSkeleton(),
        ),
        error: (_, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: CatalogError(
            strings: strings,
            onRetry: () =>
                ref.invalidate(masterTemplateDetailProvider(widget.templateId)),
          ),
        ),
        data: (template) {
          _hydrateTemplate(template);
          final versions = template.versions;
          final effectiveVersionId = _resolveSelectedVersionId(template);
          final versionAsync = effectiveVersionId == null
              ? null
              : ref.watch(
                  masterTemplateVersionProvider((
                    templateId: template.id,
                    versionId: effectiveVersionId,
                  )),
                );
          final catalogCategories =
              allCategoriesAsync.asData?.value ?? const <PlatformCategory>[];
          final catalogItems =
              allItemsAsync.asData?.value ?? const <PlatformItem>[];

          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 1000;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  wide ? 24 : 14,
                  22,
                  wide ? 24 : 14,
                  36,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: Catalog.maxWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TopBar(
                          strings: strings,
                          template: template,
                          acting: _saving,
                          onBack: () => context.go('/checklist/templates'),
                          onCreateDraft: () => _createDraft(strings, template),
                          onRetire: () => _retire(strings, template),
                        ),
                        const SizedBox(height: 16),
                        if (versions.isNotEmpty) ...[
                          _VersionStrip(
                            versions: versions,
                            selectedVersionId: effectiveVersionId,
                            onSelect: (id) {
                              setState(() {
                                _selectedVersionId = id;
                                _hydratedVersionId = null;
                              });
                            },
                          ),
                          const SizedBox(height: 14),
                        ],
                        _DetailsCard(
                          strings: strings,
                          formKey: _formKey,
                          nameController: _nameController,
                          descController: _descController,
                          enabled: !template.isRetired && !_saving,
                          saving: _saving,
                          onSave: () => _saveDetails(strings, template),
                        ),
                        const SizedBox(height: 16),
                        if (versionAsync != null)
                          versionAsync.when(
                            loading: () => const CatalogSkeleton(rows: 4),
                            error: (_, _) => CatalogError(
                              strings: strings,
                              onRetry: () => ref.invalidate(
                                masterTemplateVersionProvider((
                                  templateId: template.id,
                                  versionId: effectiveVersionId!,
                                )),
                              ),
                            ),
                            data: (version) {
                              _hydrateVersion(
                                version,
                                catalogCategories,
                              );
                              return _buildVersionEditor(
                                context,
                                strings,
                                template,
                                version,
                                catalogCategories,
                                catalogItems,
                                wide,
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildVersionEditor(
    BuildContext context,
    UiStrings strings,
    PlatformTemplateSummary template,
    PlatformTemplateVersion version,
    List<PlatformCategory> catalogCategories,
    List<PlatformItem> catalogItems,
    bool wide,
  ) {
    final editable = version.isDraft && !template.isRetired && !_saving;
    final includedCategories = _categories
        .where((c) => c.included)
        .toList(growable: false);
    final selectedItemCodes = _items.map((e) => e.code).toSet();
    final selectedItemVersionIds = _items.map((e) => e.itemVersionId).toSet();

    final categoriesPane = CatalogSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings(PlatformAdminKeys.stepTemplateCategories),
                  style: Catalog.text(16, weight: FontWeight.w700),
                ),
              ),
              CatalogButton(
                label: strings(CommonKeys.buttonSave),
                compact: true,
                isLoading: _saving,
                onPressed: editable
                    ? () => _saveCategories(strings, template.id, version.id)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _categories.length; i++)
            _CategoryTile(
              entry: _categories[i],
              first: i == 0,
              last: i == _categories.length - 1,
              enabled: editable,
              onToggle: (val) {
                setState(() {
                  _categories[i] = _categories[i].copyWith(included: val);
                });
              },
              onMoveUp: i == 0
                  ? null
                  : () {
                      setState(() {
                        final item = _categories.removeAt(i);
                        _categories.insert(i - 1, item);
                      });
                    },
              onMoveDown: i == _categories.length - 1
                  ? null
                  : () {
                      setState(() {
                        final item = _categories.removeAt(i);
                        _categories.insert(i + 1, item);
                      });
                    },
            ),
        ],
      ),
    );

    final itemsPane = CatalogSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings(PlatformAdminKeys.checklistTemplatesStructure),
                  style: Catalog.text(16, weight: FontWeight.w700),
                ),
              ),
              CatalogButton(
                label: strings(CommonKeys.buttonSave),
                compact: true,
                isLoading: _saving,
                onPressed: editable
                    ? () => _saveItems(strings, template.id, version.id)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (includedCategories.isEmpty)
            CatalogEmpty(
              title: strings(
                PlatformAdminKeys.checklistTemplatesReadinessNeedsCategories,
              ),
              body: strings(PlatformAdminKeys.emptyTemplateCategory),
            )
          else
            for (final cat in includedCategories) ...[
              _CategoryItemsSection(
                strings: strings,
                category: cat,
                items: _items
                    .where((item) => item.categoryId == cat.categoryId)
                    .toList(growable: false),
                availableToAdd: catalogItems
                    .where((item) {
                      if (item.categoryId != cat.categoryId ||
                          item.currentVersion == null ||
                          selectedItemCodes.contains(item.code)) {
                        return false;
                      }
                      final cachedVersionId = _resolvedVersionIds[item.id];
                      return cachedVersionId == null ||
                          !selectedItemVersionIds.contains(cachedVersionId);
                    })
                    .toList(growable: false),
                enabled: editable,
                onAddItem: (item) => _addItem(strings, item, cat.categoryId),
                onRemoveItem: (itemVersionId) {
                  setState(() {
                    _items.removeWhere((e) => e.itemVersionId == itemVersionId);
                  });
                },
                onMoveItem: (itemVersionId, delta) =>
                    _moveItemInCategory(cat.categoryId, itemVersionId, delta),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );

    final workflowBar = CatalogSurface(
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              CatalogPill(
                label:
                    '${includedCategories.length} ${strings(PlatformAdminKeys.pageTemplateProgressCategories)}',
                tone: includedCategories.isEmpty
                    ? CatalogTone.warn
                    : CatalogTone.info,
              ),
              CatalogPill(
                label:
                    '${_items.length} ${strings(PlatformAdminKeys.pageTemplateProgressItems)}',
                tone: _items.isEmpty ? CatalogTone.warn : CatalogTone.good,
              ),
              CatalogPill(
                label: (includedCategories.isNotEmpty && _items.isNotEmpty)
                    ? strings(PlatformAdminKeys.checklistTemplatesReadinessReady)
                    : includedCategories.isEmpty
                    ? strings(
                        PlatformAdminKeys
                            .checklistTemplatesReadinessNeedsCategories,
                      )
                    : strings(
                        PlatformAdminKeys.checklistTemplatesReadinessNeedsItems,
                      ),
                tone: (includedCategories.isNotEmpty && _items.isNotEmpty)
                    ? CatalogTone.good
                    : CatalogTone.warn,
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (version.isDraft && !template.isRetired)
                CatalogButton(
                  label: strings(PlatformAdminKeys.buttonTemplatePublish),
                  icon: Icons.publish_rounded,
                  isLoading: _saving,
                  onPressed: _saving
                      ? null
                      : () => _publish(strings, template.id, version.id),
                ),
              if (version.isPendingApproval && !template.isRetired) ...[
                CatalogButton(
                  label: strings(PlatformAdminKeys.buttonTemplateApprove),
                  icon: Icons.verified_outlined,
                  isLoading: _saving,
                  onPressed: _saving
                      ? null
                      : () => _approve(strings, template.id, version.id),
                ),
                CatalogButton(
                  label: strings(PlatformAdminKeys.buttonTemplateReject),
                  icon: Icons.close_rounded,
                  danger: true,
                  isLoading: _saving,
                  onPressed: _saving
                      ? null
                      : () => _reject(strings, template.id, version.id),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: categoriesPane),
              const SizedBox(width: 16),
              Expanded(flex: 3, child: itemsPane),
            ],
          )
        else ...[
          categoriesPane,
          const SizedBox(height: 16),
          itemsPane,
        ],
        const SizedBox(height: 16),
        workflowBar,
      ],
    );
  }

  void _hydrateTemplate(PlatformTemplateSummary template) {
    if (_hydratedTemplateId == template.id) return;
    _hydratedTemplateId = template.id;
    _nameController.text = template.name;
    _descController.text = template.description ?? '';
    _selectedVersionId ??=
        widget.initialVersionId ??
        template.draftVersion?.id ??
        template.pendingApprovalVersion?.id ??
        template.currentPublishedVersionId ??
        template.latestVersion?.id;
  }

  String? _resolveSelectedVersionId(PlatformTemplateSummary template) {
    if (_selectedVersionId != null &&
        template.versions.any((v) => v.id == _selectedVersionId)) {
      return _selectedVersionId;
    }
    return template.draftVersion?.id ??
        template.pendingApprovalVersion?.id ??
        template.currentPublishedVersionId ??
        template.latestVersion?.id;
  }

  void _hydrateVersion(
    PlatformTemplateVersion version,
    List<PlatformCategory> allCategories,
  ) {
    final versionKey = '${version.id}:${allCategories.length}';
    if (_hydratedVersionId == versionKey) return;
    _hydratedVersionId = versionKey;

    final existingById = {
      for (final c in version.categories) c.categoryId: c,
    };
    final ordered = <_EditableCategory>[
      for (final c in version.categories)
        _EditableCategory(
          categoryId: c.categoryId,
          code: c.categoryCode,
          name: c.name,
          included: c.included,
        ),
      for (final c in allCategories)
        if (c.status != 'RETIRED' && !existingById.containsKey(c.id))
          _EditableCategory(
            categoryId: c.id,
            code: c.code,
            name: c.name,
            included: false,
          ),
    ];
    _categories = ordered;

    final items = <_EditableItem>[];
    for (final cat in version.categories) {
      for (final item in cat.items) {
        if (item.itemId.isNotEmpty) {
          _resolvedVersionIds[item.itemId] = item.itemVersionId;
        }
        items.add(
          _EditableItem(
            itemVersionId: item.itemVersionId,
            categoryId: cat.categoryId,
            code: item.itemCode,
            label: item.label,
          ),
        );
      }
    }
    _items = items;
  }

  Future<void> _addItem(
    UiStrings strings,
    PlatformItem item,
    String categoryId,
  ) async {
    var versionId = _resolvedVersionIds[item.id];
    if (versionId == null) {
      await _runAction(strings, () async {
        final detail = await ref
            .read(platformConfigApiProvider)
            .itemDetail(item.id);
        final resolved = detail.publishedVersion?.id;
        if (resolved == null || resolved.isEmpty) {
          if (mounted) {
            _toast(strings(CommonKeys.stateError), error: true);
          }
          return;
        }
        _resolvedVersionIds[item.id] = resolved;
        versionId = resolved;
      });
    }
    final resolvedId = versionId;
    if (resolvedId == null || !mounted) return;
    if (_items.any((e) => e.itemVersionId == resolvedId)) return;
    setState(() {
      _items.add(
        _EditableItem(
          itemVersionId: resolvedId,
          categoryId: categoryId,
          code: item.code,
          label: item.label,
        ),
      );
    });
  }

  void _moveItemInCategory(String categoryId, String itemVersionId, int delta) {
    final inCat = _items
        .asMap()
        .entries
        .where((e) => e.value.categoryId == categoryId)
        .toList();
    final pos = inCat.indexWhere((e) => e.value.itemVersionId == itemVersionId);
    if (pos < 0) return;
    final targetPos = pos + delta;
    if (targetPos < 0 || targetPos >= inCat.length) return;
    setState(() {
      final fromIdx = inCat[pos].key;
      final toIdx = inCat[targetPos].key;
      final temp = _items[fromIdx];
      _items[fromIdx] = _items[toIdx];
      _items[toIdx] = temp;
    });
  }

  Future<void> _saveDetails(
    UiStrings strings,
    PlatformTemplateSummary template,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .updateMasterTemplate(
            template.id,
            name: _nameController.text.trim(),
            description: _descController.text.trim(),
          );
      if (mounted) _toast(strings(PlatformAdminKeys.activityActionTemplateUpdated));
    });
  }

  Future<void> _saveCategories(
    UiStrings strings,
    String templateId,
    String versionId,
  ) async {
    final selected = _categories.where((c) => c.included).toList();
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .replaceMasterTemplateCategories(templateId, versionId, [
            for (var i = 0; i < selected.length; i++)
              {
                'categoryId': selected[i].categoryId,
                'included': true,
                'sortOrder': i + 1,
              },
          ]);
      _hydratedVersionId = null;
      if (mounted) {
        _toast(
          strings(PlatformAdminKeys.activityActionTemplateCategoriesReplaced),
        );
      }
    });
  }

  Future<void> _saveItems(
    UiStrings strings,
    String templateId,
    String versionId,
  ) async {
    // Persist categories first so newly toggled categories exist before items save.
    final selected = _categories.where((c) => c.included).toList();
    final includedCategoryIds = selected.map((c) => c.categoryId).toSet();
    final payload = <Map<String, dynamic>>[];
    for (final cat in selected) {
      var order = 1;
      for (final item in _items) {
        if (item.categoryId == cat.categoryId &&
            includedCategoryIds.contains(item.categoryId)) {
          payload.add({
            'categoryId': item.categoryId,
            'itemVersionId': item.itemVersionId,
            'included': true,
            'sortOrder': order++,
          });
        }
      }
    }
    await _runAction(strings, () async {
      final actions = ref.read(platformConfigActionsProvider);
      await actions.replaceMasterTemplateCategories(templateId, versionId, [
        for (var i = 0; i < selected.length; i++)
          {
            'categoryId': selected[i].categoryId,
            'included': true,
            'sortOrder': i + 1,
          },
      ]);
      await actions.replaceMasterTemplateItems(templateId, versionId, payload);
      _hydratedVersionId = null;
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplateItemsReplaced));
      }
    });
  }

  Future<void> _createDraft(
    UiStrings strings,
    PlatformTemplateSummary template,
  ) async {
    await _runAction(strings, () async {
      final updated = await ref
          .read(platformConfigActionsProvider)
          .createMasterTemplateDraft(template.id);
      if (mounted) {
        setState(() {
          _selectedVersionId = updated.draftVersion?.id ?? updated.latestVersion?.id;
          _hydratedVersionId = null;
        });
        _toast(strings(PlatformAdminKeys.activityActionTemplateDraftCreated));
      }
    });
  }

  Future<void> _publish(
    UiStrings strings,
    String templateId,
    String versionId,
  ) async {
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .publishMasterTemplate(templateId, versionId);
      _hydratedVersionId = null;
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplatePublishRequested));
      }
    });
  }

  Future<void> _approve(
    UiStrings strings,
    String templateId,
    String versionId,
  ) async {
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .approveMasterTemplate(templateId, versionId);
      _hydratedVersionId = null;
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplatePublished));
        context.go('/checklist/templates');
      }
    });
  }

  Future<void> _reject(
    UiStrings strings,
    String templateId,
    String versionId,
  ) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CatalogDialog(
        title: strings(PlatformAdminKeys.buttonTemplateReject),
        body: CatalogField(
          controller: reasonController,
          label: strings(PlatformAdminKeys.pageTranslationReviewIssueReason),
          autofocus: true,
          validator: (_) => null,
        ),
        actions: [
          CatalogButton(
            label: strings(CommonKeys.buttonCancel),
            secondary: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          CatalogButton(
            label: strings(PlatformAdminKeys.buttonTemplateReject),
            danger: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (confirmed != true || !mounted) return;
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .rejectMasterTemplate(templateId, versionId, reason: reason);
      _hydratedVersionId = null;
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplatePublishRejected));
      }
    });
  }

  Future<void> _retire(
    UiStrings strings,
    PlatformTemplateSummary template,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CatalogDialog(
        title: strings(PlatformAdminKeys.buttonRetire),
        body: Text(
          strings(PlatformAdminKeys.dialogRetireConfirm),
          style: Catalog.body,
        ),
        actions: [
          CatalogButton(
            label: strings(CommonKeys.buttonCancel),
            secondary: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          CatalogButton(
            label: strings(PlatformAdminKeys.buttonRetire),
            danger: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .retireMasterTemplate(template.id);
      _hydratedVersionId = null;
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplateRetired));
      }
    });
  }

  Future<void> _runAction(UiStrings strings, Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
    } on AppFailure catch (failure) {
      if (!mounted) return;
      if (failure.code == 'TRANSLATION_REVIEW_REQUIRED') {
        await showTranslationIssuesDialog(context, failure);
      } else {
        _toast(
          (failure.detail ?? '').isNotEmpty
              ? failure.detail!
              : (failure.messageKey.isNotEmpty
                  ? failure.messageKey
                  : strings(CommonKeys.stateError)),
          error: true,
        );
      }
    } catch (_) {
      if (mounted) _toast(strings(CommonKeys.stateError), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? PtTheme.rose : PtTheme.deepGreen,
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({
    required this.strings,
    required this.template,
    required this.acting,
    required this.onBack,
    required this.onCreateDraft,
    required this.onRetire,
  });

  final UiStrings strings;
  final PlatformTemplateSummary template;
  final bool acting;
  final VoidCallback onBack;
  final VoidCallback onCreateDraft;
  final VoidCallback onRetire;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
    spacing: 12,
    runSpacing: 10,
    crossAxisAlignment: WrapCrossAlignment.center,
    alignment: WrapAlignment.spaceBetween,
    children: [
      Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          CatalogButton(
            label: strings(CommonKeys.buttonBack),
            icon: Icons.arrow_back_rounded,
            compact: true,
            secondary: true,
            onPressed: onBack,
          ),
          Text(
            template.name,
            style: Catalog.text(22, weight: FontWeight.w800),
          ),
          CatalogPill(label: template.code, tone: CatalogTone.info),
          CatalogPill(
            label: checklistStatusLabel(ref, template.status),
            tone: template.status == 'ACTIVE'
                ? CatalogTone.good
                : template.isRetired
                ? CatalogTone.neutral
                : CatalogTone.warn,
          ),
        ],
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (!template.isRetired &&
              template.draftVersion == null &&
              template.pendingApprovalVersion == null)
            CatalogButton(
              label: strings(CommonKeys.buttonCreateDraft),
              icon: Icons.edit_note_rounded,
              compact: true,
              secondary: true,
              onPressed: acting ? null : onCreateDraft,
            ),
          if (!template.isRetired)
            CatalogButton(
              label: strings(PlatformAdminKeys.buttonRetire),
              compact: true,
              danger: true,
              onPressed: acting ? null : onRetire,
            ),
        ],
      ),
    ],
  );
}

class _VersionStrip extends StatelessWidget {
  const _VersionStrip({
    required this.versions,
    required this.selectedVersionId,
    required this.onSelect,
  });

  final List<PlatformTemplateVersionSummary> versions;
  final String? selectedVersionId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final v in versions)
        ChoiceChip(
          label: Text('v${v.versionNo} · ${v.status}'),
          selected: v.id == selectedVersionId,
          onSelected: (_) => onSelect(v.id),
        ),
    ],
  );
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({
    required this.strings,
    required this.formKey,
    required this.nameController,
    required this.descController,
    required this.enabled,
    required this.saving,
    required this.onSave,
  });

  final UiStrings strings;
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController descController;
  final bool enabled;
  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => CatalogSurface(
    child: Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings(PlatformAdminKeys.stepTemplateDetails),
                  style: Catalog.text(16, weight: FontWeight.w700),
                ),
              ),
              CatalogButton(
                label: strings(CommonKeys.buttonSave),
                compact: true,
                isLoading: saving,
                onPressed: enabled ? onSave : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          CatalogField(
            controller: nameController,
            label: strings(PlatformAdminKeys.fieldTemplateName),
            enabled: enabled,
            validator: (value) => value == null || value.trim().isEmpty
                ? strings(CommonKeys.validationRequired)
                : null,
          ),
          const SizedBox(height: 12),
          CatalogField(
            controller: descController,
            label: strings(PlatformAdminKeys.fieldTemplateDescription),
            enabled: enabled,
            validator: (_) => null,
          ),
        ],
      ),
    ),
  );
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.entry,
    required this.first,
    required this.last,
    required this.enabled,
    required this.onToggle,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final _EditableCategory entry;
  final bool first;
  final bool last;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 6),
    decoration: BoxDecoration(
      border: first
          ? null
          : const Border(top: BorderSide(color: PtTheme.border)),
    ),
    child: Row(
      children: [
        Checkbox(
          value: entry.included,
          onChanged: enabled ? (v) => onToggle(v ?? false) : null,
        ),
        Expanded(
          child: Text(
            '${entry.name} (${entry.code})',
            style: Catalog.text(
              13,
              weight: entry.included ? FontWeight.w600 : FontWeight.w400,
              color: entry.included ? PtTheme.ink : PtTheme.muted,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.arrow_upward_rounded, size: 17),
          onPressed: enabled ? onMoveUp : null,
        ),
        IconButton(
          icon: const Icon(Icons.arrow_downward_rounded, size: 17),
          onPressed: enabled ? onMoveDown : null,
        ),
      ],
    ),
  );
}

class _CategoryItemsSection extends StatelessWidget {
  const _CategoryItemsSection({
    required this.strings,
    required this.category,
    required this.items,
    required this.availableToAdd,
    required this.enabled,
    required this.onAddItem,
    required this.onRemoveItem,
    required this.onMoveItem,
  });

  final UiStrings strings;
  final _EditableCategory category;
  final List<_EditableItem> items;
  final List<PlatformItem> availableToAdd;
  final bool enabled;
  final ValueChanged<PlatformItem> onAddItem;
  final ValueChanged<String> onRemoveItem;
  final void Function(String itemVersionId, int delta) onMoveItem;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: PtTheme.canvas,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: PtTheme.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${category.name} (${items.length} / ${items.length + availableToAdd.length})',
                style: Catalog.text(13.5, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (items.isEmpty && availableToAdd.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              strings(PlatformAdminKeys.emptyTemplateCategory),
              style: Catalog.body,
            ),
          )
        else ...[
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Checkbox(
                    value: true,
                    onChanged: enabled
                        ? (_) => onRemoveItem(items[i].itemVersionId)
                        : null,
                  ),
                  Text(
                    '${i + 1}.',
                    style: Catalog.text(
                      12,
                      weight: FontWeight.w700,
                      color: PtTheme.deepGreen,
                      tabular: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${items[i].label} (${items[i].code})',
                      style: Catalog.text(12.5, weight: FontWeight.w600),
                    ),
                  ),
                  if (enabled) ...[
                    IconButton(
                      icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                      onPressed: i == 0
                          ? null
                          : () => onMoveItem(items[i].itemVersionId, -1),
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_downward_rounded, size: 16),
                      onPressed: i == items.length - 1
                          ? null
                          : () => onMoveItem(items[i].itemVersionId, 1),
                    ),
                  ],
                ],
              ),
            ),
          if (enabled)
            for (final candidate in availableToAdd)
              InkWell(
                onTap: () => onAddItem(candidate),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Checkbox(
                        value: false,
                        onChanged: (_) => onAddItem(candidate),
                      ),
                      Expanded(
                        child: Text(
                          '${candidate.label} (${candidate.code})',
                          style: Catalog.text(12.5, color: PtTheme.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ],
    ),
  );
}

class _EditableCategory {
  const _EditableCategory({
    required this.categoryId,
    required this.code,
    required this.name,
    required this.included,
  });

  final String categoryId;
  final String code;
  final String name;
  final bool included;

  _EditableCategory copyWith({bool? included}) => _EditableCategory(
    categoryId: categoryId,
    code: code,
    name: name,
    included: included ?? this.included,
  );
}

class _EditableItem {
  const _EditableItem({
    required this.itemVersionId,
    required this.categoryId,
    required this.code,
    required this.label,
  });

  final String itemVersionId;
  final String categoryId;
  final String code;
  final String label;
}
