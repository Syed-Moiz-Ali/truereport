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

class TemplatesScreen extends ConsumerStatefulWidget {
  const TemplatesScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends ConsumerState<TemplatesScreen> {
  final _searchController = TextEditingController();
  String _search = '';
  String _status = '';
  bool _acting = false;
  bool _gridView = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final templatesAsync = ref.watch(masterTemplatesProvider);
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(wide ? 24 : 14, 22, wide ? 24 : 14, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Catalog.maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(
                    strings: strings,
                    wide: wide,
                    onCreate: () => _openCreateDialog(strings),
                  ),
                  const SizedBox(height: 12),
                  CatalogTabs(
                    labels: [
                      strings(PlatformAdminKeys.tabChecklistItems),
                      strings(PlatformAdminKeys.tabChecklistCategories),
                      strings(PlatformAdminKeys.tabChecklistOptionSets),
                      strings(PlatformAdminKeys.tabChecklistTemplates),
                    ],
                    selected: 3,
                    onSelected: (index) {
                      if (index == 0) context.go('/checklist/items');
                      if (index == 1) context.go('/checklist/categories');
                      if (index == 2) context.go('/checklist/option-sets');
                    },
                  ),
                  const SizedBox(height: 12),
                  _Toolbar(
                    strings: strings,
                    controller: _searchController,
                    status: _status,
                    gridView: _gridView,
                    onSearch: (v) => setState(() => _search = v),
                    onStatus: (v) => setState(() => _status = v),
                    onViewChanged: (grid) => setState(() => _gridView = grid),
                  ),
                  const SizedBox(height: 12),
                  templatesAsync.when(
                    loading: () => const CatalogSkeleton(),
                    error: (_, _) => CatalogError(
                      strings: strings,
                      onRetry: () => ref.invalidate(masterTemplatesProvider),
                    ),
                    data: (templates) {
                      final filtered = _filter(templates);
                      if (filtered.isEmpty) {
                        return CatalogSurface(
                          child: CatalogEmpty(
                            title: strings(
                              PlatformAdminKeys.checklistTemplatesEmptyTitle,
                            ),
                            body: strings(
                              PlatformAdminKeys.checklistTemplatesEmptyBody,
                            ),
                            actionLabel: strings(
                              PlatformAdminKeys.pageTemplatesCreate,
                            ),
                            onAction: () => _openCreateDialog(strings),
                          ),
                        );
                      }
                      if (_gridView) {
                        final cols = constraints.maxWidth >= 1040
                            ? 3
                            : constraints.maxWidth >= 680
                            ? 2
                            : 1;
                        return _TemplateGrid(
                          columns: cols,
                          templates: filtered,
                          strings: strings,
                          acting: _acting,
                          onOpen: (item) => context.go(
                            '/checklist/templates/${item.id}',
                          ),
                          onCreateDraft: (item) =>
                              _createDraft(strings, item),
                          onPublish: (item) => _publish(strings, item),
                          onApprove: (item) => _approve(strings, item),
                          onReject: (item) => _reject(strings, item),
                          onRetire: (item) => _retire(strings, item),
                        );
                      }
                      return CatalogSurface(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < filtered.length; i++)
                              _TemplateRow(
                                strings: strings,
                                template: filtered[i],
                                first: i == 0,
                                compact: !wide,
                                acting: _acting,
                                onOpen: () => context.go(
                                  '/checklist/templates/${filtered[i].id}',
                                ),
                                onCreateDraft: () =>
                                    _createDraft(strings, filtered[i]),
                                onPublish: () => _publish(strings, filtered[i]),
                                onApprove: () => _approve(strings, filtered[i]),
                                onReject: () => _reject(strings, filtered[i]),
                                onRetire: () => _retire(strings, filtered[i]),
                              ),
                          ],
                        ),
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
    if (widget.embedded) return content;
    return PlatformShell(
      currentRoute: '/checklist/templates',
      onNavigate: (route) => context.go(route),
      child: content,
    );
  }

  List<PlatformTemplateSummary> _filter(List<PlatformTemplateSummary> source) {
    final query = _search.trim().toLowerCase();
    return source
        .where((item) {
          if (_status.isNotEmpty && item.status != _status) return false;
          if (query.isEmpty) return true;
          return item.code.toLowerCase().contains(query) ||
              item.name.toLowerCase().contains(query) ||
              (item.description ?? '').toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  Future<void> _openCreateDialog(UiStrings strings) async {
    final formKey = GlobalKey<FormState>();
    final code = TextEditingController();
    final name = TextEditingController();
    final description = TextEditingController();
    final created = await showDialog<PlatformTemplateSummary>(
      context: context,
      builder: (dialogContext) {
        var saving = false;
        String? error;
        return StatefulBuilder(
          builder: (context, setDialogState) => CatalogDialog(
            title: strings(PlatformAdminKeys.dialogTemplateCreateTitle),
            body: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CatalogField(
                    controller: code,
                    label: strings(PlatformAdminKeys.fieldTemplateCode),
                    hint: 'TPL-40-CUSTOM',
                    autofocus: true,
                    enabled: !saving,
                    validator: (value) => value == null || value.trim().isEmpty
                        ? strings(CommonKeys.validationRequired)
                        : null,
                  ),
                  const SizedBox(height: 12),
                  CatalogField(
                    controller: name,
                    label: strings(PlatformAdminKeys.fieldTemplateName),
                    enabled: !saving,
                    validator: (value) => value == null || value.trim().isEmpty
                        ? strings(CommonKeys.validationRequired)
                        : null,
                  ),
                  const SizedBox(height: 12),
                  CatalogField(
                    controller: description,
                    label: strings(PlatformAdminKeys.fieldTemplateDescription),
                    enabled: !saving,
                    validator: (_) => null,
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      error!,
                      style: Catalog.text(12, color: PtTheme.rose),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              CatalogButton(
                label: strings(CommonKeys.buttonCancel),
                secondary: true,
                onPressed: saving ? null : () => Navigator.of(dialogContext).pop(),
              ),
              CatalogButton(
                label: strings(PlatformAdminKeys.pageTemplatesCreate),
                isLoading: saving,
                onPressed: saving
                    ? null
                    : () async {
                        if (!(formKey.currentState?.validate() ?? false)) return;
                        setDialogState(() {
                          saving = true;
                          error = null;
                        });
                        try {
                          final result = await ref
                              .read(platformConfigActionsProvider)
                              .createMasterTemplate(
                                code: code.text.trim(),
                                name: name.text.trim(),
                                description: description.text.trim(),
                              );
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop(result);
                          }
                        } catch (e) {
                          setDialogState(() {
                            saving = false;
                            error = _errorText(strings, e);
                          });
                        }
                      },
              ),
            ],
          ),
        );
      },
    );
    code.dispose();
    name.dispose();
    description.dispose();
    if (created != null && mounted) {
      context.go('/checklist/templates/${created.id}');
    }
  }

  Future<void> _createDraft(
    UiStrings strings,
    PlatformTemplateSummary template,
  ) async {
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .createMasterTemplateDraft(template.id);
      if (mounted) {
        context.go('/checklist/templates/${template.id}');
      }
    });
  }

  Future<void> _publish(
    UiStrings strings,
    PlatformTemplateSummary template,
  ) async {
    final draft = template.draftVersion;
    if (draft == null) return;
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .publishMasterTemplate(template.id, draft.id);
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplatePublishRequested));
      }
    });
  }

  Future<void> _approve(
    UiStrings strings,
    PlatformTemplateSummary template,
  ) async {
    final pending = template.pendingApprovalVersion;
    if (pending == null) return;
    await _runAction(strings, () async {
      await ref
          .read(platformConfigActionsProvider)
          .approveMasterTemplate(template.id, pending.id);
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplatePublished));
      }
    });
  }

  Future<void> _reject(
    UiStrings strings,
    PlatformTemplateSummary template,
  ) async {
    final pending = template.pendingApprovalVersion;
    if (pending == null) return;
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
          .rejectMasterTemplate(template.id, pending.id, reason: reason);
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
      if (mounted) {
        _toast(strings(PlatformAdminKeys.activityActionTemplateRetired));
      }
    });
  }

  Future<void> _runAction(UiStrings strings, Future<void> Function() action) async {
    if (_acting) return;
    setState(() => _acting = true);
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
      if (mounted) setState(() => _acting = false);
    }
  }

  String _errorText(UiStrings strings, Object error) {
    if (error is AppFailure) {
      if ((error.detail ?? '').isNotEmpty) return error.detail!;
      if (error.messageKey.isNotEmpty) return error.messageKey;
    }
    return strings(CommonKeys.stateError);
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

class _Header extends StatelessWidget {
  const _Header({
    required this.strings,
    required this.wide,
    required this.onCreate,
  });

  final UiStrings strings;
  final bool wide;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings(PlatformAdminKeys.pageTemplatesTitle),
              style: Catalog.pageTitle,
            ),
            const SizedBox(height: 6),
            Text(
              strings(PlatformAdminKeys.pageTemplatesHelper),
              style: Catalog.body,
            ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      CatalogButton(
        label: strings(PlatformAdminKeys.pageTemplatesCreate),
        icon: Icons.add_rounded,
        compact: !wide,
        onPressed: onCreate,
      ),
    ],
  );
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.strings,
    required this.controller,
    required this.status,
    required this.gridView,
    required this.onSearch,
    required this.onStatus,
    required this.onViewChanged,
  });

  final UiStrings strings;
  final TextEditingController controller;
  final String status;
  final bool gridView;
  final ValueChanged<String> onSearch;
  final ValueChanged<String> onStatus;
  final ValueChanged<bool> onViewChanged;

  @override
  Widget build(BuildContext context) {
    const statuses = <String>['', 'DRAFT', 'ACTIVE', 'RETIRED'];
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 340,
                child: CatalogSearch(
                  controller: controller,
                  hint: strings(CommonKeys.filterSearch),
                  onChanged: onSearch,
                ),
              ),
              for (final value in statuses)
                ChoiceChip(
                  label: Text(
                    value.isEmpty ? strings(CommonKeys.filterAll) : value,
                  ),
                  selected: status == value,
                  onSelected: (_) => onStatus(value),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: PtTheme.canvas,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: PtTheme.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Grid view',
                icon: Icon(
                  Icons.grid_view_rounded,
                  size: 18,
                  color: gridView ? PtTheme.deepGreen : PtTheme.muted,
                ),
                onPressed: () => onViewChanged(true),
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                tooltip: 'List view',
                icon: Icon(
                  Icons.view_list_rounded,
                  size: 18,
                  color: !gridView ? PtTheme.deepGreen : PtTheme.muted,
                ),
                onPressed: () => onViewChanged(false),
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TemplateGrid extends StatelessWidget {
  const _TemplateGrid({
    required this.columns,
    required this.templates,
    required this.strings,
    required this.acting,
    required this.onOpen,
    required this.onCreateDraft,
    required this.onPublish,
    required this.onApprove,
    required this.onReject,
    required this.onRetire,
  });

  final int columns;
  final List<PlatformTemplateSummary> templates;
  final UiStrings strings;
  final bool acting;
  final ValueChanged<PlatformTemplateSummary> onOpen;
  final ValueChanged<PlatformTemplateSummary> onCreateDraft;
  final ValueChanged<PlatformTemplateSummary> onPublish;
  final ValueChanged<PlatformTemplateSummary> onApprove;
  final ValueChanged<PlatformTemplateSummary> onReject;
  final ValueChanged<PlatformTemplateSummary> onRetire;

  @override
  Widget build(BuildContext context) {
    final rows = <List<PlatformTemplateSummary>>[];
    for (var i = 0; i < templates.length; i += columns) {
      rows.add(
        templates.sublist(
          i,
          i + columns > templates.length ? templates.length : i + columns,
        ),
      );
    }
    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) const SizedBox(width: 14),
                Expanded(
                  child: c < rows[r].length
                      ? _TemplateGridCard(
                          template: rows[r][c],
                          strings: strings,
                          acting: acting,
                          onOpen: () => onOpen(rows[r][c]),
                          onCreateDraft: () => onCreateDraft(rows[r][c]),
                          onPublish: () => onPublish(rows[r][c]),
                          onApprove: () => onApprove(rows[r][c]),
                          onReject: () => onReject(rows[r][c]),
                          onRetire: () => onRetire(rows[r][c]),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _TemplateGridCard extends StatefulWidget {
  const _TemplateGridCard({
    required this.template,
    required this.strings,
    required this.acting,
    required this.onOpen,
    required this.onCreateDraft,
    required this.onPublish,
    required this.onApprove,
    required this.onReject,
    required this.onRetire,
  });

  final PlatformTemplateSummary template;
  final UiStrings strings;
  final bool acting;
  final VoidCallback onOpen;
  final VoidCallback onCreateDraft;
  final VoidCallback onPublish;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onRetire;

  @override
  State<_TemplateGridCard> createState() => _TemplateGridCardState();
}

class _TemplateGridCardState extends State<_TemplateGridCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.template;
    final statusColor = switch (t.status) {
      'ACTIVE' => PtTheme.deepGreen,
      'RETIRED' => PtTheme.muted,
      _ => PtTheme.amber,
    };

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: PtTheme.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hovered ? PtTheme.deepGreen.withValues(alpha: 0.45) : PtTheme.border,
          ),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: PtTheme.ink.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const [],
        ),
        child: InkWell(
          onTap: widget.onOpen,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: PtTheme.canvas,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: PtTheme.border),
                      ),
                      child: Text(
                        t.code,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: PtTheme.ink,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        t.status,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  t.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: PtTheme.ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if ((t.description ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    t.description!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: PtTheme.muted,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 14),
                Container(height: 1, color: PtTheme.border),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      t.currentVersionNo == null
                          ? '${t.versionCount} ver'
                          : 'v${t.currentVersionNo} · ${t.versionCount} ver',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PtTheme.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: widget.acting ? null : widget.onOpen,
                      style: TextButton.styleFrom(
                        foregroundColor: PtTheme.deepGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 30),
                      ),
                      child: const Text('Open Builder'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TemplateRow extends ConsumerWidget {
  const _TemplateRow({
    required this.strings,
    required this.template,
    required this.first,
    required this.compact,
    required this.acting,
    required this.onOpen,
    required this.onCreateDraft,
    required this.onPublish,
    required this.onApprove,
    required this.onReject,
    required this.onRetire,
  });

  final UiStrings strings;
  final PlatformTemplateSummary template;
  final bool first;
  final bool compact;
  final bool acting;
  final VoidCallback onOpen;
  final VoidCallback onCreateDraft;
  final VoidCallback onPublish;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onRetire;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tone = switch (template.status) {
      'ACTIVE' => CatalogTone.good,
      'RETIRED' => CatalogTone.neutral,
      _ => CatalogTone.warn,
    };
    final draft = template.draftVersion;
    final pending = template.pendingApprovalVersion;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: first
            ? null
            : const Border(top: BorderSide(color: PtTheme.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          template.name,
                          style: Catalog.text(15.5, weight: FontWeight.w700),
                        ),
                        CatalogPill(
                          label: template.code,
                          tone: CatalogTone.info,
                        ),
                        CatalogPill(
                          label: checklistStatusLabel(ref, template.status),
                          tone: tone,
                        ),
                        if (template.currentVersionNo != null)
                          CatalogPill(
                            label: 'v${template.currentVersionNo}',
                            tone: CatalogTone.neutral,
                          ),
                        if (pending != null)
                          CatalogPill(
                            label:
                                'v${pending.versionNo} · ${strings(CommonKeys.statusPendingApproval)}',
                            tone: CatalogTone.warn,
                          )
                        else if (draft != null)
                          CatalogPill(
                            label:
                                'v${draft.versionNo} · ${strings(CommonKeys.statusDraft)}',
                            tone: CatalogTone.warn,
                          ),
                      ],
                    ),
                    if ((template.description ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(template.description!, style: Catalog.body),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CatalogButton(
                label: strings(
                  PlatformAdminKeys.checklistTemplatesButtonOpenBuilder,
                ),
                icon: Icons.tune_rounded,
                compact: true,
                secondary: true,
                onPressed: acting ? null : onOpen,
              ),
              if (!template.isRetired && draft == null && pending == null)
                CatalogButton(
                  label: strings(CommonKeys.buttonCreateDraft),
                  icon: Icons.edit_note_rounded,
                  compact: true,
                  secondary: true,
                  onPressed: acting ? null : onCreateDraft,
                ),
              if (draft != null && !template.isRetired)
                CatalogButton(
                  label: strings(PlatformAdminKeys.buttonTemplatePublish),
                  icon: Icons.publish_rounded,
                  compact: true,
                  onPressed: acting ? null : onPublish,
                ),
              if (pending != null && !template.isRetired) ...[
                CatalogButton(
                  label: strings(PlatformAdminKeys.buttonTemplateApprove),
                  icon: Icons.verified_outlined,
                  compact: true,
                  onPressed: acting ? null : onApprove,
                ),
                CatalogButton(
                  label: strings(PlatformAdminKeys.buttonTemplateReject),
                  icon: Icons.close_rounded,
                  compact: true,
                  danger: true,
                  onPressed: acting ? null : onReject,
                ),
              ],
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
      ),
    );
  }
}
