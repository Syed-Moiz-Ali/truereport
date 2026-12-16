import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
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
import 'template_diff.dart';

/// Auto-slugs an authored template name into an uppercase `A-Z0-9_` code.
String slugTemplateCode(String raw) {
  final upper = raw.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]+'), '_');
  final collapsed = upper.replaceAll(RegExp(r'_+'), '_');
  return collapsed.replaceAll(RegExp(r'^_+|_+$'), '');
}

/// View mode for `/checklist/templates`.
enum TemplatesViewMode {
  list('list'),
  grid('grid');

  const TemplatesViewMode(this.slug);
  final String slug;

  static TemplatesViewMode fromSlug(String? raw) =>
      (raw ?? '').trim().toLowerCase() == 'grid'
      ? TemplatesViewMode.grid
      : TemplatesViewMode.list;
}

/// Templates index at `/checklist/templates`.
class TemplatesPage extends ConsumerStatefulWidget {
  const TemplatesPage({
    super.key,
    this.initialQuery = '',
    this.initialStatus = '',
    this.initialView = '',
  });

  final String initialQuery;
  final String initialStatus;
  final String initialView;

  @override
  ConsumerState<TemplatesPage> createState() => _TemplatesPageState();
}

class _TemplatesPageState extends ConsumerState<TemplatesPage> {
  late final TextEditingController _search;
  late String _query;
  late String _status;
  late TemplatesViewMode _view;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery.trim();
    _status = widget.initialStatus.trim().toUpperCase();
    _view = TemplatesViewMode.fromSlug(widget.initialView);
    _search = TextEditingController(text: _query);
  }

  @override
  void didUpdateWidget(covariant TemplatesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery &&
        widget.initialQuery.trim() != _query) {
      _query = widget.initialQuery.trim();
      _search.text = _query;
    }
    if (oldWidget.initialStatus != widget.initialStatus) {
      _status = widget.initialStatus.trim().toUpperCase();
    }
    if (oldWidget.initialView != widget.initialView) {
      _view = TemplatesViewMode.fromSlug(widget.initialView);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _routeFor({String? query, String? status, TemplatesViewMode? view}) {
    final q = (query ?? _query).trim();
    final s = (status ?? _status).trim().toUpperCase();
    final v = view ?? _view;
    final params = <String, String>{
      if (q.isNotEmpty) 'q': q,
      if (s.isNotEmpty) 'status': s,
      if (v != TemplatesViewMode.list) 'view': v.slug,
    };
    return Uri(
      path: '/checklist/templates',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  void _replaceUrl({String? query, String? status, TemplatesViewMode? view}) {
    try {
      context.replace(_routeFor(query: query, status: status, view: view));
    } catch (_) {}
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  Future<void> _openCreateSheet() async {
    final strings = ref.read(uiStringsProvider);
    final created = await showPtModal<PlatformTemplateSummary>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _TemplateCreateSheet(),
    );
    if (created == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: PtPalette.accent,
        content: Text(
          strings(PlatformAdminKeys.activityActionTemplateCreated),
          style: context.ptType.body.copyWith(color: PtPalette.onAccent),
        ),
      ),
    );
    _navigate('/checklist/templates/${created.id}');
  }

  List<PlatformTemplateSummary> _filter(List<PlatformTemplateSummary> all) {
    final needle = _query.trim().toLowerCase();
    return all
        .where((t) {
          if (_status.isNotEmpty &&
              _status != 'PENDING_APPROVAL' &&
              t.status.toUpperCase() != _status) {
            return false;
          }
          if (needle.isNotEmpty) {
            final hay = '${t.name} ${t.code} ${t.description ?? ''}'
                .toLowerCase();
            if (!hay.contains(needle)) return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final isPendingMode = _status == 'PENDING_APPROVAL';
    final pendingAsync = ref.watch(
      masterTemplatesByStatusProvider('PENDING_APPROVAL'),
    );
    final pendingCount = pendingAsync.asData?.value.length ?? 0;
    final templatesAsync = isPendingMode
        ? pendingAsync
        : ref.watch(masterTemplatesProvider);
    final checklistRecords = ref.watch(statusesProvider('checklist')).value;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;

    final loaded = templatesAsync.asData?.value;
    final publishedCount = loaded == null
        ? 0
        : loaded.where((t) => t.currentPublishedVersionId != null).length;
    final draftCount = loaded == null
        ? 0
        : loaded.where((t) => t.draftVersion != null).length;
    final subtitle = loaded == null
        ? strings(PlatformAdminKeys.pageTemplatesHelper)
        : '${strings(loaded.length == 1 ? PlatformAdminKeys.templatesCountOne : PlatformAdminKeys.templatesCountMany, {'count': '${loaded.length}'})} · '
              '${strings(publishedCount == 1 ? PlatformAdminKeys.checklistPublishedOne : PlatformAdminKeys.checklistPublishedMany, {'count': '$publishedCount'})} · '
              '${strings(draftCount == 1 ? PlatformAdminKeys.templateVersionsOne : PlatformAdminKeys.templateVersionsMany, {'count': '$draftCount'})}';

    final createBtn = PtButton(
      key: const Key('templates-create'),
      label: strings(PlatformAdminKeys.pageTemplatesCreate),
      icon: Icons.add_rounded,
      onPressed: _openCreateSheet,
    );

    final floatingAction = !isDesktop
        ? PtFloatingAction(
            key: const Key('templates-create'),
            label: strings(PlatformAdminKeys.pageTemplatesCreate),
            icon: Icons.add_rounded,
            onPressed: _openCreateSheet,
          )
        : null;

    final availableStatuses = <String>[
      if (checklistRecords != null && checklistRecords.isNotEmpty)
        for (final r in checklistRecords) r.code
      else ...const <String>['ACTIVE', 'DRAFT', 'RETIRED'],
    ];

    return PtShell(
      currentRoute: '/checklist/templates',
      onNavigate: _navigate,
      floatingAction: floatingAction,
      child: SingleChildScrollView(
        padding: context.ptGutterInsets.add(
          EdgeInsets.only(top: 24, bottom: isDesktop ? 32 : 180),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: PtLayout.maxContent),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ChecklistPageHeader(
                  title: strings(PlatformAdminKeys.pageTemplatesTitle),
                  subtitle: subtitle,
                  primaryAction: isDesktop ? createBtn : null,
                ),
                const SizedBox(height: 16),
                const ChecklistTabBar(currentRoute: '/checklist/templates'),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    SizedBox(
                      width: isDesktop ? 320 : double.infinity,
                      child: PtField(
                        key: const Key('templates-search'),
                        label: strings(CommonKeys.filterSearch),
                        controller: _search,
                        hintText: strings(
                          PlatformAdminKeys.filterTemplateSearchItems,
                        ),
                        onChanged: (value) {
                          setState(() => _query = value);
                          _replaceUrl(query: value);
                        },
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _StatusChip(
                          key: const Key('templates-status-all'),
                          label: strings(CommonKeys.filterAll),
                          selected: _status.isEmpty,
                          onTap: () {
                            setState(() => _status = '');
                            _replaceUrl(status: '');
                          },
                        ),
                        for (final code in availableStatuses)
                          _StatusChip(
                            key: Key('templates-status-$code'),
                            label: checklistStatusLabel(ref, code),
                            selected: _status == code.toUpperCase(),
                            onTap: () {
                              final next = code.toUpperCase();
                              setState(() => _status = next);
                              _replaceUrl(status: next);
                            },
                          ),
                        _StatusChip(
                          key: const Key('templates-status-PENDING_APPROVAL'),
                          label: strings(
                            PlatformAdminKeys.approvalsPending,
                            <String, Object?>{'count': '$pendingCount'},
                          ),
                          selected: isPendingMode,
                          onTap: () {
                            setState(() => _status = 'PENDING_APPROVAL');
                            _replaceUrl(status: 'PENDING_APPROVAL');
                          },
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PtIconButton(
                          key: const Key('templates-view-list'),
                          icon: Icons.view_list_rounded,
                          semanticLabel: strings(CommonKeys.buttonNext),
                          onPressed: () {
                            setState(() => _view = TemplatesViewMode.list);
                            _replaceUrl(view: TemplatesViewMode.list);
                          },
                        ),
                        PtIconButton(
                          key: const Key('templates-view-grid'),
                          icon: Icons.grid_view_rounded,
                          semanticLabel: strings(CommonKeys.buttonPrevious),
                          onPressed: () {
                            setState(() => _view = TemplatesViewMode.grid);
                            _replaceUrl(view: TemplatesViewMode.grid);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                templatesAsync.when(
                  loading: () => const PtSkeleton(
                    key: Key('templates-loading'),
                    height: 280,
                  ),
                  error: (_, _) => PtError(
                    key: const Key('templates-error'),
                    message: strings(CommonKeys.stateError),
                    retryLabel: strings(CommonKeys.buttonRetry),
                    onRetry: () => ref.invalidate(masterTemplatesProvider),
                  ),
                  data: (all) {
                    if (isPendingMode && all.isEmpty) {
                      return PtEmpty(
                        key: const Key('templates-pending-empty'),
                        icon: Icons.fact_check_outlined,
                        title: strings(PlatformAdminKeys.approvalsEmptyTitle),
                        message: strings(PlatformAdminKeys.approvalsEmptyBody),
                      );
                    }
                    if (all.isEmpty) {
                      return PtEmpty(
                        key: const Key('templates-empty'),
                        icon: Icons.fact_check_outlined,
                        title: strings(
                          PlatformAdminKeys.checklistTemplatesEmptyTitle,
                        ),
                        message: strings(
                          PlatformAdminKeys.checklistTemplatesEmptyBody,
                        ),
                        action: isDesktop
                            ? PtButton(
                                label: strings(
                                  PlatformAdminKeys.pageTemplatesCreate,
                                ),
                                variant: PtButtonVariant.tonal,
                                onPressed: _openCreateSheet,
                              )
                            : null,
                      );
                    }
                    final filtered = _filter(all);
                    if (filtered.isEmpty) {
                      return PtEmpty(
                        key: const Key('templates-no-results'),
                        icon: Icons.search_off_rounded,
                        title: strings(CommonKeys.emptySearch),
                        message: strings(PlatformAdminKeys.pageTemplatesHelper),
                        action: PtButton(
                          key: const Key('templates-clear-filters'),
                          label: strings(CommonKeys.buttonBack),
                          variant: PtButtonVariant.tonal,
                          onPressed: () {
                            setState(() {
                              _query = '';
                              _status = '';
                              _search.clear();
                            });
                            _replaceUrl(query: '', status: '');
                          },
                        ),
                      );
                    }
                    if (_view == TemplatesViewMode.grid && !isPendingMode) {
                      return _TemplatesGrid(
                        templates: filtered,
                        checklistRecords: checklistRecords,
                        onOpen: (t) =>
                            _navigate('/checklist/templates/${t.id}'),
                      );
                    }
                    return _TemplatesList(
                      templates: filtered,
                      checklistRecords: checklistRecords,
                      isDesktop: isDesktop,
                      onOpen: (t) => _navigate('/checklist/templates/${t.id}'),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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

String _submittedLine(UiStrings strings, PlatformTemplateSummary template) {
  final by = strings(PlatformAdminKeys.approvalsSubmittedBy, <String, Object?>{
    'name': template.submittedBy ?? '',
  });
  final at = template.submittedAt;
  if (at == null || at.isEmpty) return by;
  try {
    return '$by · ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.parse(at))}';
  } catch (_) {
    return '$by · $at';
  }
}

int _templateItemsCount(PlatformTemplateSummary t) =>
    t.categories.fold<int>(0, (sum, c) => sum + c.includedCount);

class _TemplatesList extends ConsumerWidget {
  const _TemplatesList({
    required this.templates,
    required this.checklistRecords,
    required this.isDesktop,
    required this.onOpen,
  });

  final List<PlatformTemplateSummary> templates;
  final Iterable<ReferenceRecord>? checklistRecords;
  final bool isDesktop;
  final ValueChanged<PlatformTemplateSummary> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;

    return PtSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < templates.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _buildRow(context, ref, strings, type, templates[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    WidgetRef ref,
    UiStrings strings,
    PtType type,
    PlatformTemplateSummary template,
  ) {
    final statusTone = ptToneFromString(
      referenceRecordForStatus(checklistRecords, template.status)?.tone,
    );
    final versionNo =
        template.currentVersionNo ?? template.latestVersion?.versionNo ?? 1;
    final itemsCount = _templateItemsCount(template);

    return Material(
      key: Key('template-row-${template.code}'),
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onOpen(template),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(template.name, style: type.cardTitle),
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            template.code,
                            style: type.micro.copyWith(color: PtPalette.muted),
                          ),
                        ),
                        const SizedBox(height: 4),
                        TranslationRowBadge(
                          strings: strings,
                          translations: template.translations,
                          fields: const <String>['name', 'description'],
                        ),
                        if (template.pendingApprovalVersion != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            _submittedLine(strings, template),
                            style: type.micro.copyWith(color: PtPalette.muted),
                          ),
                          const SizedBox(height: 4),
                          PendingDiffSummary(template: template),
                        ],
                      ],
                    ),
                  ),
                  if (isDesktop) ...[
                    const SizedBox(width: 12),
                    PtPill(
                      label: 'v$versionNo',
                      tone: PtTone.info,
                      showDot: false,
                    ),
                    const SizedBox(width: 8),
                    PtPill(
                      label: strings(
                        template.versionCount == 1
                            ? PlatformAdminKeys.templateVersionsOne
                            : PlatformAdminKeys.templateVersionsMany,
                        {'count': '${template.versionCount}'},
                      ),
                      showDot: false,
                    ),
                    const SizedBox(width: 8),
                    PtPill(
                      label: strings(
                        itemsCount == 1
                            ? PlatformAdminKeys.templateItemsOne
                            : PlatformAdminKeys.templateItemsMany,
                        {'count': '$itemsCount'},
                      ),
                      showDot: false,
                    ),
                    const SizedBox(width: 8),
                    PtPill(
                      label: checklistStatusLabel(ref, template.status),
                      tone: statusTone,
                    ),
                  ],
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: PtPalette.muted,
                  ),
                ],
              ),
              if (!isDesktop) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    PtPill(
                      label: 'v$versionNo',
                      tone: PtTone.info,
                      showDot: false,
                    ),
                    PtPill(
                      label: strings(
                        template.versionCount == 1
                            ? PlatformAdminKeys.templateVersionsOne
                            : PlatformAdminKeys.templateVersionsMany,
                        {'count': '${template.versionCount}'},
                      ),
                      showDot: false,
                    ),
                    PtPill(
                      label: strings(
                        itemsCount == 1
                            ? PlatformAdminKeys.templateItemsOne
                            : PlatformAdminKeys.templateItemsMany,
                        {'count': '$itemsCount'},
                      ),
                      showDot: false,
                    ),
                    PtPill(
                      label: checklistStatusLabel(ref, template.status),
                      tone: statusTone,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplatesGrid extends ConsumerWidget {
  const _TemplatesGrid({
    required this.templates,
    required this.checklistRecords,
    required this.onOpen,
  });

  final List<PlatformTemplateSummary> templates;
  final Iterable<ReferenceRecord>? checklistRecords;
  final ValueChanged<PlatformTemplateSummary> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= PtBreakpoints.tablet
            ? 3
            : (constraints.maxWidth >= PtBreakpoints.phone ? 2 : 1);
        const gap = 16.0;
        final cardWidth = (constraints.maxWidth - (cols - 1) * gap) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in templates)
              SizedBox(
                width: cardWidth,
                child: PtSurface(
                  key: Key('template-card-${t.code}'),
                  padding: const EdgeInsets.all(18),
                  child: InkWell(
                    onTap: () => onOpen(t),
                    borderRadius: BorderRadius.circular(
                      context.ptShape.cardRadius,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.name, style: type.cardTitle),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            t.code,
                            style: type.micro.copyWith(color: PtPalette.muted),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            PtPill(
                              label:
                                  'v${t.currentVersionNo ?? t.latestVersion?.versionNo ?? 1}',
                              tone: PtTone.info,
                              showDot: false,
                            ),
                            PtPill(
                              label: strings(
                                _templateItemsCount(t) == 1
                                    ? PlatformAdminKeys.templateItemsOne
                                    : PlatformAdminKeys.templateItemsMany,
                                {'count': '${_templateItemsCount(t)}'},
                              ),
                              showDot: false,
                            ),
                            PtPill(
                              label: checklistStatusLabel(ref, t.status),
                              tone: ptToneFromString(
                                referenceRecordForStatus(
                                  checklistRecords,
                                  t.status,
                                )?.tone,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TemplateCreateSheet extends ConsumerStatefulWidget {
  const _TemplateCreateSheet();

  @override
  ConsumerState<_TemplateCreateSheet> createState() =>
      _TemplateCreateSheetState();
}

class _TemplateCreateSheetState extends ConsumerState<_TemplateCreateSheet> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _nameFocus = FocusNode();
  String? _nameError;
  String? _submitError;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _submit(UiStrings strings) async {
    final name = _name.text.trim();
    final code = slugTemplateCode(name);
    if (name.isEmpty || code.isEmpty) {
      setState(() => _nameError = strings(CommonKeys.validationRequired));
      _nameFocus.requestFocus();
      return;
    }

    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      final created = await ref
          .read(platformConfigActionsProvider)
          .createMasterTemplate(
            code: code,
            name: name,
            description: _description.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final code = slugTemplateCode(_name.text);

    return PtSheet(
      key: const Key('template-create-sheet'),
      title: strings(PlatformAdminKeys.dialogTemplateCreateTitle),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_submitError != null) ...[
            PtBanner(tone: PtTone.danger, message: _submitError!),
            const SizedBox(height: 12),
          ],
          PtField(
            key: const Key('template-create-name'),
            label: '${strings(PlatformAdminKeys.fieldTemplateName)} *',
            controller: _name,
            focusNode: _nameFocus,
            errorText: _nameError,
            onChanged: (_) => setState(() => _nameError = null),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  strings(PlatformAdminKeys.fieldTemplateCode),
                  style: type.meta,
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  code.isEmpty ? '—' : code,
                  key: const Key('template-create-code'),
                  style: type.meta.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PtField(
            key: const Key('template-create-description'),
            label: strings(PlatformAdminKeys.fieldTemplateDescription),
            controller: _description,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PtButton(
                label: strings(CommonKeys.buttonCancel),
                variant: PtButtonVariant.ghost,
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 8),
              PtButton(
                key: const Key('template-create-submit'),
                label: strings(PlatformAdminKeys.pageTemplatesCreate),
                busy: _saving,
                onPressed: _saving ? null : () => _submit(strings),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
