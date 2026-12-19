import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/templates/template_builder_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Workshop Admin Templates Index ("The Bench") — renders inside
/// [WorkshopAdminShell] at `/workshop/templates`.
class TemplatesTab extends ConsumerStatefulWidget {
  const TemplatesTab({
    this.initialQuery = '',
    this.initialStatus = '',
    this.initialScope = '',
    super.key,
  });

  final String initialQuery;
  final String initialStatus;
  final String initialScope;

  @override
  ConsumerState<TemplatesTab> createState() => _TemplatesTabState();
}

class _TemplatesTabState extends ConsumerState<TemplatesTab> {
  late final TextEditingController _search = TextEditingController(
    text: widget.initialQuery,
  );
  late String _status = widget.initialStatus;
  late String _scope = widget.initialScope;

  @override
  void didUpdateWidget(TemplatesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery &&
        _search.text != widget.initialQuery) {
      _search.text = widget.initialQuery;
    }
    if (oldWidget.initialStatus != widget.initialStatus) {
      _status = widget.initialStatus;
    }
    if (oldWidget.initialScope != widget.initialScope) {
      _scope = widget.initialScope;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _syncUrl() {
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final qp = <String, String>{};
    final q = _search.text.trim();
    if (q.isNotEmpty) qp['q'] = q;
    if (_status.isNotEmpty) qp['status'] = _status;
    if (_scope.isNotEmpty) qp['scope'] = _scope;
    router.replace(
      Uri(
        path: '/workshop/templates',
        queryParameters: qp.isEmpty ? null : qp,
      ).toString(),
    );
  }

  void _clearFilters() {
    setState(() {
      _search.clear();
      _status = '';
      _scope = '';
    });
    _syncUrl();
  }

  Future<void> _create() async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/templates/new');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const TemplateBuilderPage()),
    );
    if (mounted) {
      ref.invalidate(templatesProvider);
    }
  }

  void _open(String id) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/templates/$id');
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => TemplateBuilderPage(templateId: id),
          ),
        )
        .then((_) {
          if (mounted) {
            ref.invalidate(templatesProvider);
          }
        });
  }

  Future<void> _clone(TemplateSummary source) async {
    final t = UiStrings.of(context);
    try {
      final cloned = await ref.read(adminApiProvider).cloneTemplate(source.id);
      if (!mounted) return;
      ref.invalidate(templatesProvider);
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go('/workshop/templates/${cloned.id}?autoDraft=true');
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              TemplateBuilderPage(templateId: cloned.id, autoDraft: true),
        ),
      );
      if (mounted) {
        ref.invalidate(templatesProvider);
      }
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t(WorkshopAdminKeys.actionFailed)),
          behavior: SnackBarBehavior.floating,
          backgroundColor: WsPalette.ink,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final templatesAsync = ref.watch(templatesProvider);
    final templateStatuses =
        ref.watch(statusesProvider('template')).value ??
        const <ReferenceRecord>[];
    final loaded = templatesAsync.asData?.value;

    final workshopCount = loaded?.where((e) => !e.isPlatform).length;
    final platformCount = loaded?.where((e) => e.isPlatform).length;
    final subtitle = loaded == null
        ? null
        : t(WorkshopAdminKeys.templatesCountSummary)
            .replaceAll('{workshop}', wsLtr('$workshopCount'))
            .replaceAll('{platform}', wsLtr('$platformCount'));

    final statusFilters = <({String code, String label})>[
      for (final record in templateStatuses)
        if (record.selectable && record.code != 'PENDING_APPROVAL')
          (
            code: record.code,
            label:
                referenceLabelFor(record, strings: t) ??
                humanizeReferenceCode(record.code),
          ),
    ];

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.gutter.add(
            const EdgeInsetsDirectional.symmetric(vertical: 24),
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t(WorkshopAdminKeys.templatesTitle),
                            style: type.page.copyWith(color: WsPalette.ink),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              style: type.meta.copyWith(color: WsPalette.muted),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    WsButton(
                      key: const Key('templates-add-button'),
                      label: t(WorkshopAdminKeys.newTemplate),
                      variant: WsButtonVariant.primary,
                      onPressed: _create,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                WsField(
                  key: const Key('templates-search'),
                  label: t(WorkshopAdminKeys.search),
                  hintText: t(WorkshopAdminKeys.search),
                  controller: _search,
                  onChanged: (_) {
                    setState(() {});
                    _syncUrl();
                  },
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        t(WorkshopAdminKeys.templatesSource),
                        style: type.meta.copyWith(color: WsPalette.muted),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        key: const Key('templates-scope-all'),
                        label: t(WorkshopAdminKeys.filterAll),
                        count: loaded?.length,
                        selected: _scope.isEmpty,
                        onTap: () {
                          setState(() => _scope = '');
                          _syncUrl();
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        key: const Key('templates-scope-WORKSHOP'),
                        label: t(WorkshopAdminKeys.templatesScopeWorkshop),
                        count: workshopCount,
                        selected: _scope == 'WORKSHOP',
                        onTap: () {
                          setState(() => _scope = 'WORKSHOP');
                          _syncUrl();
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        key: const Key('templates-scope-PLATFORM'),
                        label: t(WorkshopAdminKeys.templatesScopePlatform),
                        count: platformCount,
                        selected: _scope == 'PLATFORM',
                        onTap: () {
                          setState(() => _scope = 'PLATFORM');
                          _syncUrl();
                        },
                      ),
                      if (statusFilters.isNotEmpty) ...[
                        const SizedBox(width: 16),
                        Container(width: 1, height: 22, color: WsPalette.border),
                        const SizedBox(width: 16),
                        Text(
                          t(WorkshopAdminKeys.status),
                          style: type.meta.copyWith(color: WsPalette.muted),
                        ),
                        const SizedBox(width: 8),
                        _FilterChip(
                          key: const Key('templates-status-all'),
                          label: t(WorkshopAdminKeys.templatesAllStatuses),
                          count: loaded?.length,
                          selected: _status.isEmpty,
                          onTap: () {
                            setState(() => _status = '');
                            _syncUrl();
                          },
                        ),
                        for (final f in statusFilters) ...[
                          const SizedBox(width: 8),
                          _FilterChip(
                            key: Key('templates-status-${f.code}'),
                            label: f.label,
                            count: loaded
                                ?.where((tpl) => tpl.status == f.code)
                                .length,
                            selected: _status == f.code,
                            onTap: () {
                              setState(() => _status = f.code);
                              _syncUrl();
                            },
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                templatesAsync.when(
                  loading: () => const WsSkeleton(
                    key: Key('templates-loading'),
                    lines: 5,
                  ),
                  error: (_, _) => WsError(
                    key: const Key('templates-error'),
                    message: t(WorkshopAdminKeys.commonLoadFailed),
                    retryLabel: t(WorkshopAdminKeys.retryAction),
                    onRetry: () => ref.invalidate(templatesProvider),
                  ),
                  data: (all) {
                    if (all.isEmpty) {
                      return WsEmpty(
                        key: const Key('templates-empty'),
                        title: t(WorkshopAdminKeys.templatesEmptyTitle),
                        action: WsButton(
                          label: t(WorkshopAdminKeys.newTemplate),
                          variant: WsButtonVariant.tonal,
                          onPressed: _create,
                        ),
                      );
                    }
                    final q = _search.text.trim().toLowerCase();
                    final visible = all.where((tpl) {
                      if (_scope == 'PLATFORM' && !tpl.isPlatform) return false;
                      if (_scope == 'WORKSHOP' && tpl.isPlatform) return false;
                      if (_status.isNotEmpty && tpl.status != _status) {
                        return false;
                      }
                      if (q.isEmpty) return true;
                      return tpl.name.toLowerCase().contains(q) ||
                          tpl.serviceType.toLowerCase().contains(q) ||
                          (tpl.vehicleType ?? '').toLowerCase().contains(q);
                    }).toList(growable: false);

                    if (visible.isEmpty) {
                      return WsEmpty(
                        key: const Key('templates-no-results'),
                        title: t(WorkshopAdminKeys.templatesNoResults),
                        action: WsButton(
                          key: const Key('templates-clear-filters'),
                          label: t(WorkshopAdminKeys.jobsClearFilters),
                          variant: WsButtonVariant.tonal,
                          onPressed: _clearFilters,
                        ),
                      );
                    }

                    return WsSurface(
                      key: const Key('templates-list-surface'),
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < visible.length; i++) ...[
                            if (i > 0)
                              const Divider(height: 1, color: WsPalette.border),
                            _TemplateRow(
                              template: visible[i],
                              statuses: templateStatuses,
                              onTap: () => _open(visible[i].id),
                              // TPL2-02: the server clones any visible
                              // non-branch template into this branch; a
                              // branch's own template is edited, not cloned.
                              onClone:
                                  visible[i].scope == TemplateScope.workshop
                                  ? null
                                  : () => _clone(visible[i]),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final text = count == null ? label : '$label ${wsLtr('$count')}';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(WsShape.pill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? WsPalette.accent : WsPalette.card,
            borderRadius: BorderRadius.circular(WsShape.pill),
            border: Border.all(
              color: selected ? WsPalette.accent : WsPalette.border,
            ),
          ),
          child: Text(
            text,
            style: type.meta.copyWith(
              color: selected ? WsPalette.onAccent : WsPalette.ink,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _TemplateRow extends StatelessWidget {
  const _TemplateRow({
    required this.template,
    required this.statuses,
    required this.onTap,
    this.onClone,
  });

  final TemplateSummary template;
  final List<ReferenceRecord> statuses;
  final VoidCallback onTap;
  final VoidCallback? onClone;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final statusBadge = _resolveStatus(t, statuses, template.status);
    final scopeLabel = template.isPlatform
        ? t(WorkshopAdminKeys.templatesScopePlatform)
        : t(WorkshopAdminKeys.templatesScopeWorkshop);
    final relUpdated = template.updatedAt.isEmpty
        ? ''
        : wsRelativeTime(
            DateTime.tryParse(template.updatedAt),
            minutes: t(WorkshopAdminKeys.dashAgoMinutes),
            hours: t(WorkshopAdminKeys.dashAgoHours),
            days: t(WorkshopAdminKeys.dashAgoDays),
          );

    final meta = wsMetaLine([
      humanizeReferenceCode(template.serviceType),
      if ((template.vehicleType ?? '').isNotEmpty)
        humanizeReferenceCode(template.vehicleType!),
      t(WorkshopAdminKeys.templateItemsCount, {'count': template.itemCount}),
      if (relUpdated.isNotEmpty) relUpdated,
    ]);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('template-${template.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      template.name,
                      style: type.cardTitle.copyWith(color: WsPalette.ink),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      meta,
                      style: type.meta.copyWith(color: WsPalette.muted),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        WsPill(label: scopeLabel, tone: WsTone.neutral),
                        if (template.currentVersion != null)
                          WsPill(
                            label: wsLtr('v${template.currentVersion}'),
                            tone: WsTone.neutral,
                          ),
                        WsPill(
                          label: statusBadge.label,
                          tone: statusBadge.tone,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onClone != null) ...[
                const SizedBox(width: 12),
                WsButton(
                  key: Key('clone-template-${template.id}'),
                  label: t(WorkshopAdminKeys.tmplDuplicate),
                  variant: WsButtonVariant.tonal,
                  onPressed: onClone,
                ),
              ],
            ],
          ),
        ),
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
