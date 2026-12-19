import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';
import 'package:template_editor/template_editor.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../checklist/checklist_status.dart';
import '../localization/inline_translation_models.dart';
import '../localization/inline_translation_tabs.dart';
import '../localization/translation_issue_dialog.dart';
import 'template_diff.dart';
import 'template_editor_mapping.dart';
import 'template_stage_section.dart';

/// Template builder at `/checklist/templates/:id`.
class TemplateBuilderPage extends ConsumerStatefulWidget {
  const TemplateBuilderPage({
    super.key,
    required this.templateId,
    this.initialVersionId,
  });

  final String templateId;
  final String? initialVersionId;

  @override
  ConsumerState<TemplateBuilderPage> createState() =>
      _TemplateBuilderPageState();
}

class _TemplateBuilderPageState extends ConsumerState<TemplateBuilderPage> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _nameFocus = FocusNode();

  String? _selectedVersionId;
  String? _hydratedTemplateId;
  String? _hydratedVersionId;
  String? _nameError;
  bool _saving = false;
  Map<String, Map<String, String>> _dirtyTranslations =
      const <String, Map<String, String>>{};

  final TemplateEditorController _editor = TemplateEditorController();
  final Map<String, String> _resolvedVersionIds = <String, String>{};

  @override
  void didUpdateWidget(covariant TemplateBuilderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.templateId != widget.templateId) {
      _selectedVersionId = widget.initialVersionId;
      _hydratedTemplateId = null;
      _hydratedVersionId = null;
    } else if (oldWidget.initialVersionId != widget.initialVersionId &&
        widget.initialVersionId != null) {
      _selectedVersionId = widget.initialVersionId;
      _hydratedVersionId = null;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _nameFocus.dispose();
    _editor.dispose();
    super.dispose();
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  void _replaceVersionUrl(String templateId, String versionId) {
    try {
      context.replace('/checklist/templates/$templateId?versionId=$versionId');
    } catch (_) {}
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

    _editor.hydrateCategories(
      versionCategories: [
        for (final c in version.categories) templateEditorCategoryFromView(c),
      ],
      catalogCategories: [
        for (final c in allCategories)
          if (c.status != 'RETIRED') templateEditorCategoryFromCatalog(c),
      ],
    );

    final items = <TemplateEditorItem>[];
    for (final cat in version.categories) {
      for (final item in cat.items) {
        if (item.itemId.isNotEmpty) {
          _resolvedVersionIds[item.itemId] = item.itemVersionId;
        }
        items.add(templateEditorItemFromView(item, cat.categoryId));
      }
    }
    _editor.setItems(items);
    _editor.setStages([
      for (final stage in version.stages)
        TemplateEditorStage(
          id: stage.id,
          code: stage.code,
          name: stage.nameEn,
          nameAr: stage.nameAr,
          sortOrder: stage.sortOrder,
          itemVersionIds: stage.itemVersionIds,
          prerequisiteStageCode: stage.prerequisiteStageCode,
        ),
    ]);
  }

  Future<void> _saveDetails(
    UiStrings strings,
    PlatformTemplateSummary template,
  ) async {
    if (_nameController.text.trim().isEmpty) {
      setState(() => _nameError = strings(CommonKeys.validationRequired));
      _nameFocus.requestFocus();
      return;
    }
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .updateMasterTemplate(
            template.id,
            name: _nameController.text.trim(),
            description: _descController.text.trim(),
            translations: _dirtyTranslations,
          );
      _dirtyTranslations = const <String, Map<String, String>>{};
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplateUpdated));
      }
    });
  }

  Future<void> _saveStructure(
    UiStrings strings,
    String templateId,
    String versionId,
  ) async {
    final selected = _editor.categories.where((c) => c.included).toList();
    final includedIds = selected.map((c) => c.categoryId).toSet();
    final itemPayload = <Map<String, dynamic>>[];
    for (final cat in selected) {
      var order = 1;
      for (final item in _editor.items) {
        if (item.categoryId == cat.categoryId &&
            includedIds.contains(item.categoryId)) {
          itemPayload.add({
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
      await actions.replaceMasterTemplateItems(
        templateId,
        versionId,
        itemPayload,
      );
      _hydratedVersionId = null;
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplateItemsReplaced));
      }
    });
  }

  /// TPL4-01: persists the optional stage configuration of the selected
  /// draft version. Stage ids round-trip so a rename keeps the stage (and its
  /// generated code); new stages send no id and get one from the server.
  Future<void> _saveStages(
    UiStrings strings,
    String templateId,
    String versionId,
  ) async {
    final payload = <Map<String, dynamic>>[
      for (var i = 0; i < _editor.stages.length; i++)
        {
          if (_editor.stages[i].id != null) 'id': _editor.stages[i].id,
          'nameEn': _editor.stages[i].name,
          if (_editor.stages[i].nameAr != null)
            'nameAr': _editor.stages[i].nameAr,
          'sortOrder': i,
          'itemVersionIds': _editor.stages[i].itemVersionIds,
          if (_editor.stages[i].prerequisiteStageCode != null)
            'prerequisiteStageCode': _editor.stages[i].prerequisiteStageCode,
        },
    ];
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .replaceMasterTemplateStages(templateId, versionId, payload);
      _hydratedVersionId = null;
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplateItemsReplaced));
      }
    });
  }

  Future<void> _addItem(
    UiStrings strings,
    TemplateEditorItemOption option,
    String categoryId,
  ) async {
    var versionId = _resolvedVersionIds[option.itemId];
    if (versionId == null) {
      await _runAction(strings, () async {
        final detail = await ref
            .read(platformConfigApiProvider)
            .itemDetail(option.itemId);
        final resolved = detail.publishedVersion?.id;
        if (resolved == null || resolved.isEmpty) {
          if (mounted) _toast(strings(CommonKeys.stateError), error: true);
          return;
        }
        _resolvedVersionIds[option.itemId] = resolved;
        versionId = resolved;
      });
    }
    final resolvedId = versionId;
    if (resolvedId == null || !mounted) return;
    setState(() {
      _editor.addItem(
        TemplateEditorItem(
          itemVersionId: resolvedId,
          categoryId: categoryId,
          code: option.code,
          label: option.label,
        ),
      );
    });
  }

  void _moveItemInCategory(String categoryId, String itemVersionId, int delta) {
    setState(() {
      _editor.moveItemInCategory(categoryId, itemVersionId, delta);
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
        final nextId =
            updated.draftVersion?.id ?? updated.latestVersion?.id ?? '';
        setState(() {
          _selectedVersionId = nextId.isEmpty ? null : nextId;
          _hydratedVersionId = null;
        });
        if (nextId.isNotEmpty) _replaceVersionUrl(template.id, nextId);
        _toast(strings(PlatformAdminKeys.activityActionTemplateDraftCreated));
      }
    });
  }

  Future<void> _publishWithConfirm(
    UiStrings strings,
    PlatformTemplateSummary template,
    String versionId,
  ) async {
    final confirmed = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PtSheet(
        key: const Key('template-publish-sheet'),
        title: strings(PlatformAdminKeys.buttonTemplatePublish),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${template.name} (${template.code})',
              style: context.ptType.body,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 8),
                PtButton(
                  key: const Key('template-publish-confirm'),
                  label: strings(PlatformAdminKeys.buttonTemplatePublish),
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .publishMasterTemplate(template.id, versionId);
      _hydratedVersionId = null;
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplatePublished));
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
        _navigate('/checklist/templates');
      }
    });
  }

  Future<void> _reject(
    UiStrings strings,
    String templateId,
    String versionId,
  ) async {
    final reasonController = TextEditingController();
    final confirmed = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PtSheet(
        key: const Key('template-reject-sheet'),
        title: strings(PlatformAdminKeys.buttonTemplateReject),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PtField(
              key: const Key('template-reject-reason'),
              label: strings(
                PlatformAdminKeys.pageTranslationReviewIssueReason,
              ),
              controller: reasonController,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 8),
                PtButton(
                  key: const Key('template-reject-confirm'),
                  label: strings(PlatformAdminKeys.buttonTemplateReject),
                  variant: PtButtonVariant.danger,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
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
        _toast(
          strings(PlatformAdminKeys.activityActionTemplatePublishRejected),
        );
      }
    });
  }

  Future<void> _retire(
    UiStrings strings,
    PlatformTemplateSummary template,
  ) async {
    final confirmed = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PtSheet(
        key: const Key('template-retire-sheet'),
        title: strings(PlatformAdminKeys.buttonRetire),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings(PlatformAdminKeys.dialogRetireConfirm),
              style: context.ptType.body,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 8),
                PtButton(
                  key: const Key('template-retire-confirm'),
                  label: strings(PlatformAdminKeys.buttonRetire),
                  variant: PtButtonVariant.danger,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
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

  Future<void> _openAddItemPicker(
    UiStrings strings,
    TemplateEditorCategory category,
    List<TemplateEditorItemOption> available,
  ) async {
    final picked = await showPtModal<TemplateEditorItemOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _ItemPickerSheet(categoryName: category.name, available: available),
    );
    if (picked == null || !mounted) return;
    await _addItem(strings, picked, category.categoryId);
  }

  Future<void> _runAction(
    UiStrings strings,
    Future<void> Function() action,
  ) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() => _saving = false);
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
    } catch (error) {
      if (mounted) _toast(error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String message, {bool error = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: error ? PtPalette.danger : PtPalette.accent,
        content: Text(
          message,
          style: context.ptType.body.copyWith(color: PtPalette.onAccent),
        ),
      ),
    );
  }

  Future<void> _toggleSelfService(
    UiStrings strings,
    PlatformTemplateSummary template,
    PlatformTemplateVersion version,
    bool enabled,
  ) async {
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .updateMasterTemplateSelfService(template.id, version.id, enabled);
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplateUpdated));
      }
    });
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
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;

    return detailAsync.when(
      loading: () => Padding(
        padding: context.ptGutterInsets.add(
          const EdgeInsets.symmetric(vertical: 24),
        ),
        child: const PtSkeleton(
          key: Key('template-builder-loading'),
          height: 360,
        ),
      ),
      error: (_, _) => Padding(
        padding: context.ptGutterInsets.add(
          const EdgeInsets.symmetric(vertical: 24),
        ),
        child: PtError(
          key: const Key('template-builder-error'),
          message: strings(CommonKeys.stateError),
          retryLabel: strings(CommonKeys.buttonRetry),
          onRetry: () =>
              ref.invalidate(masterTemplateDetailProvider(widget.templateId)),
        ),
      ),
      data: (template) {
        _hydrateTemplate(template);
        final effectiveVersionId = _resolveSelectedVersionId(template);
        final versionAsync = effectiveVersionId == null
            ? null
            : ref.watch(
                masterTemplateVersionProvider((
                  templateId: template.id,
                  versionId: effectiveVersionId,
                )),
              );
        final loadedVersion = versionAsync?.asData?.value;
        final catalogCategories =
            allCategoriesAsync.asData?.value ?? const <PlatformCategory>[];
        final catalogItems =
            allItemsAsync.asData?.value ?? const <PlatformItem>[];

        final canCreateDraft =
            !template.isRetired &&
            template.draftVersion == null &&
            template.pendingApprovalVersion == null;
        final canPublish =
            loadedVersion != null &&
            loadedVersion.isDraft &&
            !template.isRetired;
        final currentUserId = ref
            .watch(authControllerProvider)
            .asData
            ?.value
            ?.user
            .id;
        final selfSubmitted =
            loadedVersion != null &&
            loadedVersion.isPendingApproval &&
            template.submittedById != null &&
            template.submittedById == currentUserId;
        final canApprove =
            loadedVersion != null &&
            loadedVersion.isPendingApproval &&
            !template.isRetired &&
            !selfSubmitted;
        final canReject = canApprove;
        final canRetire = !template.isRetired;

        Widget? primaryAction;
        String? primaryKind;
        if (canPublish) {
          primaryKind = 'publish';
          primaryAction = PtButton(
            key: const Key('template-builder-primary'),
            label: strings(PlatformAdminKeys.buttonTemplatePublish),
            busy: _saving,
            onPressed: _saving
                ? null
                : () =>
                      _publishWithConfirm(strings, template, loadedVersion.id),
          );
        } else if (canApprove) {
          primaryKind = 'approve';
          primaryAction = PtButton(
            key: const Key('template-builder-primary'),
            label: strings(PlatformAdminKeys.buttonTemplateApprove),
            busy: _saving,
            onPressed: _saving
                ? null
                : () => _approve(strings, template.id, loadedVersion.id),
          );
        } else if (canCreateDraft) {
          primaryKind = 'create-draft';
          primaryAction = PtButton(
            key: const Key('template-builder-primary'),
            label: strings(CommonKeys.buttonCreateDraft),
            busy: _saving,
            onPressed: _saving ? null : () => _createDraft(strings, template),
          );
        }

        Widget? floatingAction;
        if (!isDesktop && primaryAction != null) {
          floatingAction = PtFloatingAction(
            key: const Key('template-builder-primary'),
            label: canPublish
                ? strings(PlatformAdminKeys.buttonTemplatePublish)
                : (canApprove
                      ? strings(PlatformAdminKeys.buttonTemplateApprove)
                      : strings(CommonKeys.buttonCreateDraft)),
            icon: canPublish
                ? Icons.publish_rounded
                : (canApprove
                      ? Icons.verified_outlined
                      : Icons.edit_note_rounded),
            loading: _saving,
            onPressed: _saving
                ? null
                : () {
                    if (canPublish) {
                      _publishWithConfirm(strings, template, loadedVersion.id);
                    } else if (canApprove) {
                      _approve(strings, template.id, loadedVersion.id);
                    } else if (canCreateDraft) {
                      _createDraft(strings, template);
                    }
                  },
          );
        }

        final overflowItems = <PopupMenuEntry<String>>[
          if (canCreateDraft && primaryKind != 'create-draft')
            PopupMenuItem<String>(
              value: 'create-draft',
              child: Text(strings(CommonKeys.buttonCreateDraft)),
            ),
          if (canReject)
            PopupMenuItem<String>(
              value: 'reject',
              child: Text(strings(PlatformAdminKeys.buttonTemplateReject)),
            ),
          if (canRetire)
            PopupMenuItem<String>(
              value: 'retire',
              child: Text(strings(PlatformAdminKeys.buttonRetire)),
            ),
        ];

        final selectedSummary = effectiveVersionId == null
            ? null
            : template.versions
                  .where((v) => v.id == effectiveVersionId)
                  .firstOrNull;
        final isReadOnlyVersion =
            template.isRetired ||
            (selectedSummary != null && selectedSummary.status != 'DRAFT');

        return PtPageFrame(
          floatingAction: floatingAction,
          child: SingleChildScrollView(
            padding: context.ptGutterInsets.add(
              EdgeInsets.only(top: 24, bottom: isDesktop ? 32 : 180),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: PtLayout.maxContent,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(
                      context,
                      strings,
                      template,
                      selectedSummary,
                      isDesktop: isDesktop,
                      primaryAction: isDesktop ? primaryAction : null,
                      overflowItems: overflowItems,
                      onOverflow: (value) {
                        if (value == 'create-draft') {
                          _createDraft(strings, template);
                        } else if (value == 'reject' && loadedVersion != null) {
                          _reject(strings, template.id, loadedVersion.id);
                        } else if (value == 'retire') {
                          _retire(strings, template);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    if (isReadOnlyVersion) ...[
                      PtBanner(
                        key: const Key('template-builder-readonly-banner'),
                        tone: PtTone.warning,
                        message: strings(
                          PlatformAdminKeys.alertVersionImmutable,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (loadedVersion != null &&
                        loadedVersion.isPendingApproval) ...[
                      TemplateDiffSection(
                        template: template,
                        pendingVersion: loadedVersion,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (selfSubmitted) ...[
                      PtBanner(
                        key: const Key('template-builder-self-approval'),
                        tone: PtTone.warning,
                        message: strings(
                          PlatformAdminKeys.approvalsSelfSubmitted,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (template.versions.isNotEmpty) ...[
                      _VersionStrip(
                        versions: template.versions,
                        selectedVersionId: effectiveVersionId,
                        canCreateDraft: canCreateDraft,
                        saving: _saving,
                        onSelect: (id) {
                          setState(() {
                            _selectedVersionId = id;
                            _hydratedVersionId = null;
                          });
                          _replaceVersionUrl(template.id, id);
                        },
                        onCreateDraft: () => _createDraft(strings, template),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (loadedVersion != null) ...[
                      _buildSelfServiceToggle(strings, template, loadedVersion),
                      const SizedBox(height: 16),
                    ],
                    _buildDetailsCard(
                      context,
                      strings,
                      template,
                      editable: !template.isRetired && !_saving,
                    ),
                    const SizedBox(height: 16),
                    if (versionAsync != null)
                      versionAsync.when(
                        loading: () => const PtSkeleton(height: 280),
                        error: (_, _) => PtError(
                          message: strings(CommonKeys.stateError),
                          retryLabel: strings(CommonKeys.buttonRetry),
                          onRetry: () => ref.invalidate(
                            masterTemplateVersionProvider((
                              templateId: template.id,
                              versionId: effectiveVersionId!,
                            )),
                          ),
                        ),
                        data: (version) {
                          _hydrateVersion(version, catalogCategories);
                          return _buildStructureSection(
                            context,
                            strings,
                            template,
                            version,
                            catalogItems,
                            isDesktop: isDesktop,
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context,
    UiStrings strings,
    PlatformTemplateSummary template,
    PlatformTemplateVersionSummary? selectedVersion, {
    required bool isDesktop,
    required Widget? primaryAction,
    required List<PopupMenuEntry<String>> overflowItems,
    required ValueChanged<String> onOverflow,
  }) {
    final type = context.ptType;
    final checklistRecords = ref.watch(statusesProvider('checklist')).value;
    final statusTone = ptToneFromString(
      referenceRecordForStatus(checklistRecords, template.status)?.tone,
    );

    final titleBlock = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PtIconButton(
          key: const Key('template-builder-back'),
          icon: Icons.arrow_back_rounded,
          semanticLabel: strings(CommonKeys.buttonBack),
          onPressed: () => _navigate('/checklist/templates'),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(template.name, style: type.display),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      template.code,
                      style: type.meta.copyWith(
                        color: PtPalette.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  PtPill(
                    key: const Key('template-builder-status-pill'),
                    label: checklistStatusLabel(ref, template.status),
                    tone: statusTone,
                  ),
                  if (selectedVersion != null)
                    PtPill(
                      key: const Key('template-builder-version-pill'),
                      label:
                          'v${selectedVersion.versionNo} · ${checklistStatusLabel(ref, selectedVersion.status)}',
                      tone: ptToneFromString(
                        referenceRecordForStatus(
                          checklistRecords,
                          selectedVersion.status,
                        )?.tone,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (overflowItems.isNotEmpty)
          PopupMenuButton<String>(
            key: const Key('template-builder-overflow'),
            onSelected: onOverflow,
            itemBuilder: (_) => overflowItems,
            child: const Padding(
              padding: EdgeInsets.all(10),
              child: Icon(Icons.more_horiz_rounded),
            ),
          ),
        if (primaryAction != null) ...[const SizedBox(width: 8), primaryAction],
      ],
    );

    if (!isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: titleBlock),
          if (overflowItems.isNotEmpty) actions,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 16),
        actions,
      ],
    );
  }

  Widget _buildDetailsCard(
    BuildContext context,
    UiStrings strings,
    PlatformTemplateSummary template, {
    required bool editable,
  }) {
    final type = context.ptType;
    return PtSurface(
      key: const Key('template-builder-details'),
      header: Row(
        children: [
          Expanded(
            child: Text(
              strings(PlatformAdminKeys.pageTemplateBuilderTitle),
              style: type.panelTitle,
            ),
          ),
          if (editable)
            PtButton(
              key: const Key('template-builder-save-details'),
              label: strings(CommonKeys.buttonSave),
              variant: PtButtonVariant.tonal,
              busy: _saving,
              onPressed: _saving ? null : () => _saveDetails(strings, template),
            ),
        ],
      ),
      child: InlineTranslationTabs(
        key: const Key('template-builder-translation-tabs'),
        entityType: 'TEMPLATE',
        entityId: template.id,
        initialTranslations: template.translations,
        fields: [
          TranslationFieldSpec(
            field: 'name',
            label: strings(PlatformAdminKeys.reviewFieldName),
            sourceText: _nameController.text.trim(),
          ),
          TranslationFieldSpec(
            field: 'description',
            label: strings(PlatformAdminKeys.reviewFieldDescription),
            sourceText: _descController.text.trim(),
            multiline: true,
          ),
        ],
        onTranslationsChanged: (value) => _dirtyTranslations = value,
        onChanged: () =>
            ref.invalidate(masterTemplateDetailProvider(template.id)),
        sourceContent: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PtField(
              key: const Key('template-builder-name'),
              label: '${strings(PlatformAdminKeys.fieldTemplateName)} *',
              controller: _nameController,
              focusNode: _nameFocus,
              errorText: _nameError,
              onChanged: (_) => setState(() => _nameError = null),
            ),
            const SizedBox(height: 14),
            PtField(
              key: const Key('template-builder-description'),
              label: strings(PlatformAdminKeys.fieldTemplateDescription),
              controller: _descController,
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelfServiceToggle(
    UiStrings strings,
    PlatformTemplateSummary template,
    PlatformTemplateVersion version,
  ) {
    final editable = !template.isRetired && !_saving;
    return PtSurface(
      key: const Key('template-builder-self-service'),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Checkbox(
            key: const Key('template-builder-self-service-checkbox'),
            value: version.selfServiceEnabled,
            onChanged: editable
                ? (value) => _toggleSelfService(
                    strings,
                    template,
                    version,
                    value ?? false,
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strings(PlatformAdminKeys.pageLanguagesAppTechnician),
              style: context.ptType.body,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStructureSection(
    BuildContext context,
    UiStrings strings,
    PlatformTemplateSummary template,
    PlatformTemplateVersion version,
    List<PlatformItem> catalogItems, {
    required bool isDesktop,
  }) {
    final type = context.ptType;
    final editable = version.isDraft && !template.isRetired && !_saving;
    final includedCategories = _editor.categories
        .where((c) => c.included)
        .toList(growable: false);
    final catalogOptions = <TemplateEditorItemOption>[
      for (final item in catalogItems) templateEditorOptionFromCatalog(item),
    ];

    final categoriesCard = PtSurface(
      key: const Key('template-builder-categories'),
      header: Text(
        strings(PlatformAdminKeys.stepTemplateCategories),
        style: type.panelTitle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _editor.categories.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _buildCategoryRow(strings, type, i, editable),
          ],
        ],
      ),
    );

    final itemsCard = PtSurface(
      key: const Key('template-builder-items'),
      header: Row(
        children: [
          Expanded(
            child: Text(
              strings(PlatformAdminKeys.checklistTemplatesStructure),
              style: type.panelTitle,
            ),
          ),
          if (editable)
            PtButton(
              key: const Key('template-builder-save-structure'),
              label: strings(CommonKeys.buttonSave),
              variant: PtButtonVariant.tonal,
              busy: _saving,
              onPressed: _saving
                  ? null
                  : () => _saveStructure(strings, template.id, version.id),
            ),
        ],
      ),
      child: includedCategories.isEmpty
          ? PtEmpty(
              icon: Icons.category_outlined,
              title: strings(
                PlatformAdminKeys.checklistTemplatesReadinessNeedsCategories,
              ),
              message: strings(PlatformAdminKeys.emptyTemplateCategory),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < includedCategories.length; c++) ...[
                  if (c > 0) const Divider(height: 24),
                  _buildCategoryItemsBlock(
                    context,
                    strings,
                    type,
                    includedCategories[c],
                    _editor.itemsInCategory(includedCategories[c].categoryId),
                    availableItemOptions(
                      categoryId: includedCategories[c].categoryId,
                      catalog: catalogOptions,
                      selected: _editor.items,
                      resolvedVersionIds: _resolvedVersionIds,
                    ),
                    editable: editable,
                  ),
                ],
              ],
            ),
    );

    final stageSection = version.stagesEnabled || version.stages.isNotEmpty
        ? TemplateStageSection(
            controller: _editor,
            editable: editable,
            saving: _saving,
            onSave: () => _saveStages(strings, template.id, version.id),
          )
        : null;

    if (!isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          categoriesCard,
          const SizedBox(height: 16),
          itemsCard,
          if (stageSection != null) ...[
            const SizedBox(height: 16),
            stageSection,
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 340, child: categoriesCard),
            const SizedBox(width: 16),
            Expanded(child: itemsCard),
          ],
        ),
        if (stageSection != null) ...[const SizedBox(height: 16), stageSection],
      ],
    );
  }

  Widget _buildCategoryRow(
    UiStrings strings,
    PtType type,
    int index,
    bool editable,
  ) {
    final cat = _editor.categories[index];
    final count = _editor.itemsInCategory(cat.categoryId).length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Checkbox(
            key: Key('template-cat-toggle-${cat.code}'),
            value: cat.included,
            onChanged: editable
                ? (v) => setState(
                    () => _editor.toggleCategoryIncluded(
                      cat.categoryId,
                      v ?? false,
                    ),
                  )
                : null,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cat.name, style: type.body),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${cat.code} · $count',
                    style: type.micro.copyWith(color: PtPalette.muted),
                  ),
                ),
              ],
            ),
          ),
          if (editable) ...[
            PtIconButton(
              key: Key('template-cat-up-${cat.code}'),
              icon: Icons.arrow_upward_rounded,
              semanticLabel: strings(CommonKeys.buttonMoveUp),
              onPressed: index > 0
                  ? () => setState(() {
                      _editor.moveCategory(index, -1);
                    })
                  : null,
            ),
            PtIconButton(
              key: Key('template-cat-down-${cat.code}'),
              icon: Icons.arrow_downward_rounded,
              semanticLabel: strings(CommonKeys.buttonMoveDown),
              onPressed: index < _editor.categories.length - 1
                  ? () => setState(() {
                      _editor.moveCategory(index, 1);
                    })
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryItemsBlock(
    BuildContext context,
    UiStrings strings,
    PtType type,
    TemplateEditorCategory category,
    List<TemplateEditorItem> items,
    List<TemplateEditorItemOption> available, {
    required bool editable,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${category.name} (${items.length})',
                style: type.cardTitle,
              ),
            ),
            if (editable && available.isNotEmpty)
              PtButton(
                key: Key('template-cat-add-item-${category.code}'),
                label: strings(PlatformAdminKeys.buttonTemplateAddItem),
                variant: PtButtonVariant.tonal,
                onPressed: () =>
                    _openAddItemPicker(strings, category, available),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Text(
            strings(PlatformAdminKeys.emptyTemplateCategory),
            style: type.meta,
          )
        else
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              key: Key('template-item-row-${items[i].code}'),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(items[i].label, style: type.body),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            items[i].code,
                            style: type.micro.copyWith(color: PtPalette.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (editable) ...[
                    PtIconButton(
                      key: Key('template-item-up-${items[i].code}'),
                      icon: Icons.arrow_upward_rounded,
                      semanticLabel: strings(CommonKeys.buttonMoveUp),
                      onPressed: i > 0
                          ? () => _moveItemInCategory(
                              category.categoryId,
                              items[i].itemVersionId,
                              -1,
                            )
                          : null,
                    ),
                    PtIconButton(
                      key: Key('template-item-down-${items[i].code}'),
                      icon: Icons.arrow_downward_rounded,
                      semanticLabel: strings(CommonKeys.buttonMoveDown),
                      onPressed: i < items.length - 1
                          ? () => _moveItemInCategory(
                              category.categoryId,
                              items[i].itemVersionId,
                              1,
                            )
                          : null,
                    ),
                    PtIconButton(
                      key: Key('template-item-remove-${items[i].code}'),
                      icon: Icons.delete_outline_rounded,
                      semanticLabel: strings(CommonKeys.buttonDelete),
                      onPressed: () => setState(
                        () => _editor.removeItem(items[i].itemVersionId),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _VersionStrip extends ConsumerWidget {
  const _VersionStrip({
    required this.versions,
    required this.selectedVersionId,
    required this.canCreateDraft,
    required this.saving,
    required this.onSelect,
    required this.onCreateDraft,
  });

  final List<PlatformTemplateVersionSummary> versions;
  final String? selectedVersionId;
  final bool canCreateDraft;
  final bool saving;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreateDraft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final locale = Localizations.localeOf(context).languageCode;
    final checklistRecords = ref.watch(statusesProvider('checklist')).value;

    return PtSurface(
      key: const Key('template-builder-versions'),
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final v in versions)
            _buildChip(context, ref, type, locale, checklistRecords, v),
          if (canCreateDraft)
            PtButton(
              key: const Key('template-builder-create-draft'),
              label: strings(CommonKeys.buttonCreateDraft),
              variant: PtButtonVariant.tonal,
              busy: saving,
              onPressed: saving ? null : onCreateDraft,
            ),
        ],
      ),
    );
  }

  Widget _buildChip(
    BuildContext context,
    WidgetRef ref,
    PtType type,
    String locale,
    Iterable<ReferenceRecord>? records,
    PlatformTemplateVersionSummary v,
  ) {
    final selected = v.id == selectedVersionId;
    final statusLabel = checklistStatusLabel(ref, v.status);
    final formattedDate = _formatDate(v.publishedAt, locale);
    final text = formattedDate == null
        ? 'v${v.versionNo} · $statusLabel'
        : 'v${v.versionNo} · $statusLabel · $formattedDate';

    return ChoiceChip(
      key: Key('template-version-chip-${v.versionNo}'),
      label: Text(text, style: type.meta),
      selected: selected,
      onSelected: (_) => onSelect(v.id),
    );
  }

  String? _formatDate(String? raw, String locale) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return null;
    return DateFormat.yMMMd(locale).format(parsed.toLocal());
  }
}

class _ItemPickerSheet extends ConsumerWidget {
  const _ItemPickerSheet({required this.categoryName, required this.available});

  final String categoryName;
  final List<TemplateEditorItemOption> available;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;

    return PtSheet(
      key: const Key('template-item-picker-sheet'),
      title: categoryName,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: available.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final item = available[index];
            return Material(
              color: Colors.transparent,
              child: ListTile(
                key: Key('template-picker-item-${item.code}'),
                title: Text(item.label, style: type.body),
                subtitle: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(item.code, style: type.micro),
                ),
                trailing: Text(
                  strings(PlatformAdminKeys.buttonTemplateAddItem),
                  style: type.meta.copyWith(color: PtPalette.accent),
                ),
                onTap: () => Navigator.of(context).pop(item),
              ),
            );
          },
        ),
      ),
    );
  }
}
