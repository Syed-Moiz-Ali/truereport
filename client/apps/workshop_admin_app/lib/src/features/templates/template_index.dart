import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/templates/template_pills.dart';
import 'package:workshop_admin_app/src/features/templates/template_route_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/shared/list_chrome.dart';
import 'package:workshop_admin_app/src/workshop_clock.dart';

/// Template index â€” one surface, hairline rows, status pills.
///
/// Reads `templatesProvider` only (name, service, vehicle, status, version,
/// item count, updatedAt). Search and status filtering happen client-side over
/// the same snapshot; no counts or compliance metrics are derived.
class TemplateIndex extends ConsumerStatefulWidget {
  const TemplateIndex({super.key});

  @override
  ConsumerState<TemplateIndex> createState() => _TemplateIndexState();
}

class _TemplateIndexState extends ConsumerState<TemplateIndex> {
  final TextEditingController _search = TextEditingController();
  String _status = '';
  String _scope = '';
  bool _gridView = true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final templates = ref.watch(templatesProvider);
    final templateStatuses = ref.watch(statusesProvider('template')).value;
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: ws.pagePadding(constraints.maxWidth),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: ws.contentMaxWidth),
              child: templates.when(
                loading: () => const _IndexSkeleton(),
                error: (error, _) => _IndexError(
                  onRetry: () => ref.invalidate(templatesProvider),
                ),
                data: (all) =>
                    _content(all, constraints.maxWidth, templateStatuses),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _content(
    List<TemplateSummary> all,
    double width,
    List<ReferenceRecord>? templateStatuses,
  ) {
    final t = UiStrings.of(context);
    final ws = context.ws;
    final wide = width >= 900;
    final filtered = _filtered(all, templateStatuses);
    final filters = <({String code, String label})>[
      (code: '', label: t(WorkshopAdminKeys.filterAll)),
      for (final record in templateStatuses ?? const <ReferenceRecord>[])
        if (record.selectable && record.code != 'PENDING_APPROVAL')
          (
            code: record.code,
            label:
                referenceLabelFor(record, strings: t) ??
                humanizeReferenceCode(record.code),
          ),
    ];
    final counts = <String, int>{
      '': all.length,
      for (final filter in filters.skip(1))
        filter.code: all.where((tpl) => tpl.status == filter.code).length,
    };
    final workshopCount = all.where((tpl) => !tpl.isPlatform).length;
    final platformCount = all.where((tpl) => tpl.isPlatform).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        if (width < 520) ...[
          Text(
            t(WorkshopAdminKeys.templateListTitle),
            style: ws.pageTitle.copyWith(
              fontSize: 26,
              letterSpacing: -0.6,
              color: ws.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t(WorkshopAdminKeys.templatesSubtitle),
            style: ws.meta.copyWith(color: ws.muted),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TemplatePillButton(
              label: t(WorkshopAdminKeys.newTemplate),
              icon: Icons.add,
              onPressed: () => _create(),
            ),
          ),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t(WorkshopAdminKeys.templateListTitle),
                      style: ws.pageTitle.copyWith(
                        fontSize: 30,
                        letterSpacing: -0.6,
                        color: ws.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t(WorkshopAdminKeys.templatesSubtitle),
                      style: ws.meta.copyWith(color: ws.muted),
                    ),
                  ],
                ),
              ),
              TemplatePillButton(
                label: t(WorkshopAdminKeys.newTemplate),
                icon: Icons.add,
                onPressed: () => _create(),
              ),
            ],
          ),
        const SizedBox(height: 18),
        WorkshopFilterToolbar(
          searchController: _search,
          searchKey: const Key('templates-search'),
          searchHint: t(WorkshopAdminKeys.search),
          onSearchChanged: (_) => setState(() {}),
          showViewToggle: wide,
          gridView: _gridView,
          gridTooltip: t(WorkshopAdminKeys.templateViewGrid),
          listTooltip: t(WorkshopAdminKeys.templateViewList),
          onViewModeChanged: (v) => setState(() => _gridView = v),
          filters: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TemplatePillChip(
                  label: t(WorkshopAdminKeys.filterAll),
                  count: all.length,
                  selected: _scope.isEmpty,
                  onTap: () => setState(() => _scope = ''),
                ),
                const SizedBox(width: 6),
                TemplatePillChip(
                  label: t(WorkshopAdminKeys.workshop),
                  count: workshopCount,
                  selected: _scope == 'WORKSHOP',
                  onTap: () => setState(() => _scope = 'WORKSHOP'),
                ),
                const SizedBox(width: 6),
                TemplatePillChip(
                  label: 'Platform',
                  count: platformCount,
                  selected: _scope == 'PLATFORM',
                  onTap: () => setState(() => _scope = 'PLATFORM'),
                ),
                const SizedBox(width: 14),
                Container(width: 1, height: 22, color: ws.border),
                const SizedBox(width: 14),
                for (final entry in filters) ...[
                  TemplatePillChip(
                    label: entry.label,
                    count: counts[entry.code] ?? 0,
                    selected: _status == entry.code,
                    onTap: () => setState(() => _status = entry.code),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (all.isEmpty)
          _EmptyIndex(onCreate: _create)
        else if (filtered.isEmpty)
          _NoResults(
            onClear: () => setState(() {
              _search.clear();
              _status = '';
              _scope = '';
            }),
          )
        else if (_gridView && width >= 680)
          _grid(filtered, width)
        else
          Container(
            decoration: BoxDecoration(
              color: ws.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: ws.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < filtered.length; i++)
                  _row(filtered[i], i == 0, wide),
              ],
            ),
          ),
        const SizedBox(height: 28),
      ],
    );
  }

  Widget _grid(List<TemplateSummary> items, double width) {
    final cols = width >= 1060 ? 3 : 2;
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 14.0;
        final cardWidth =
            (constraints.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final tpl in items)
              SizedBox(
                width: cardWidth,
                child: _templateCard(tpl),
              ),
          ],
        );
      },
    );
  }

  Widget _templateCard(TemplateSummary template) {
    final ws = context.ws;
    final t = UiStrings.of(context);
    final updated = WorkshopClock.formatDate(context, template.updatedAt);
    return WorkshopHoverCard(
      onTap: () => _open(template.id),
      child: Container(
        key: Key('template-${template.id}'),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const TemplateGlyph(size: 36),
                const SizedBox(width: 10),
                _ScopePill(isPlatform: template.isPlatform),
                const Spacer(),
                TemplateStatusPill(status: template.status),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              template.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ws.cardTitle.copyWith(
                color: ws.ink,
                fontSize: 16,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                WorkshopMetaTag(label: humanizeReferenceCode(template.serviceType)),
                if ((template.vehicleType ?? '').isNotEmpty)
                  WorkshopMetaTag(
                    label: humanizeReferenceCode(template.vehicleType!),
                  ),
                WorkshopMetaTag(
                  label: t(WorkshopAdminKeys.templateItemsCount, {
                    'count': template.itemCount,
                  }),
                ),
                if (template.currentVersion != null)
                  WorkshopMetaTag(label: 'v${template.currentVersion}'),
              ],
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: ws.border),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    updated,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ws.meta.copyWith(color: ws.muted, fontSize: 11.5),
                  ),
                ),
                if (template.isPlatform)
                  TemplatePillButton(
                    key: Key('clone-template-${template.id}'),
                    label: t(WorkshopAdminKeys.tmplDuplicate),
                    icon: Icons.copy_all_outlined,
                    variant: TemplatePillVariant.outline,
                    compact: true,
                    onPressed: () => _clone(template),
                  )
                else
                  Icon(Icons.arrow_forward_rounded, size: 17, color: ws.muted),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<TemplateSummary> _filtered(
    List<TemplateSummary> all,
    List<ReferenceRecord>? templateStatuses,
  ) {
    final query = _search.text.trim().toLowerCase();
    return all
        .where((template) {
          if (_scope == 'PLATFORM' && !template.isPlatform) return false;
          if (_scope == 'WORKSHOP' && template.isPlatform) return false;
          if (_status.isNotEmpty && template.status != _status) {
            return false;
          }
          if (query.isEmpty) {
            return true;
          }
          final statusLabel = referenceStatusText(
            templateStatuses,
            template.status,
           strings: UiStrings.of(context));
          return template.name.toLowerCase().contains(query) ||
              template.serviceType.toLowerCase().contains(query) ||
              (template.vehicleType ?? '').toLowerCase().contains(query) ||
              statusLabel.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  Widget _row(TemplateSummary template, bool first, bool wide) {
    final ws = context.ws;
    final t = UiStrings.of(context);
    final updated = WorkshopClock.formatDate(context, template.updatedAt);
    final meta = [
      humanizeReferenceCode(template.serviceType),
      if ((template.vehicleType ?? '').isNotEmpty)
        humanizeReferenceCode(template.vehicleType!),
      t(WorkshopAdminKeys.templateItemsCount, {'count': template.itemCount}),
      if (template.currentVersion != null) 'v${template.currentVersion}',
    ].join(' · ');
    return _RowHover(
      onTap: () => _open(template.id),
      child: Container(
        key: Key('template-${template.id}'),
        padding: EdgeInsetsDirectional.fromSTEB(16, 14, wide ? 16 : 12, 14),
        decoration: BoxDecoration(
          border: first
              ? null
              : BorderDirectional(top: BorderSide(color: ws.border)),
        ),
        child: Row(
          crossAxisAlignment: wide
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(top: wide ? 0 : 2),
              child: const TemplateGlyph(size: 34),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          template.name,
                          style: ws.body.copyWith(
                            color: ws.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _ScopePill(isPlatform: template.isPlatform),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    wide
                        ? meta
                        : [
                            humanizeReferenceCode(template.serviceType),
                            if ((template.vehicleType ?? '').isNotEmpty)
                              humanizeReferenceCode(template.vehicleType!),
                          ].join(' · '),
                    maxLines: wide ? 1 : 2,
                    overflow: wide ? TextOverflow.ellipsis : null,
                    style: ws.meta.copyWith(color: ws.muted),
                  ),
                  if (!wide) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        TemplateStatusPill(status: template.status),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            [
                              t(WorkshopAdminKeys.templateItemsCount, {
                                'count': template.itemCount,
                              }),
                              if (template.currentVersion != null)
                                'v${template.currentVersion}',
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ws.meta.copyWith(color: ws.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (wide) ...[
              if (template.isPlatform) ...[
                TemplatePillButton(
                  key: Key('clone-template-${template.id}'),
                  label: t(WorkshopAdminKeys.tmplDuplicate),
                  icon: Icons.copy_all_outlined,
                  variant: TemplatePillVariant.outline,
                  compact: true,
                  onPressed: () => _clone(template),
                ),
                const SizedBox(width: 10),
              ],
              const SizedBox(width: 12),
              TemplateStatusPill(status: template.status),
              const SizedBox(width: 18),
              SizedBox(
                width: 96,
                child: Text(
                  updated,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ws.meta.copyWith(color: ws.muted),
                ),
              ),
            ],
            const SizedBox(width: 6),
            Padding(
              padding: EdgeInsetsDirectional.only(top: wide ? 0 : 6),
              child: Icon(Icons.chevron_right, size: 18, color: ws.muted),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _create() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const TemplateBuilderPage(),
      ),
    );
    if (mounted) {
      ref.invalidate(templatesProvider);
    }
  }

  void _open(String id) {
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
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(t(WorkshopAdminKeys.actionFailed))));
      }
    }
  }
}

class _RowHover extends StatefulWidget {
  const _RowHover({required this.child, required this.onTap});
  final Widget child;
  final VoidCallback onTap;

  @override
  State<_RowHover> createState() => _RowHoverState();
}

class _RowHoverState extends State<_RowHover> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: ColoredBox(
          color: _hover ? context.ws.canvas : Colors.transparent,
          child: widget.child,
        ),
      ),
    );
  }
}

class _EmptyIndex extends StatelessWidget {
  const _EmptyIndex({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final t = UiStrings.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 44, 24, 44),
      decoration: BoxDecoration(
        color: ws.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ws.border),
      ),
      child: Column(
        children: [
          const TemplateGlyph(size: 52),
          const SizedBox(height: 16),
          Text(
            t(WorkshopAdminKeys.templatesEmptyTitle),
            textAlign: TextAlign.center,
            style: ws.sectionTitle.copyWith(color: ws.ink),
          ),
          const SizedBox(height: 6),
          Text(
            t(WorkshopAdminKeys.templatesEmptyBody),
            textAlign: TextAlign.center,
            style: ws.body.copyWith(color: ws.muted),
          ),
          const SizedBox(height: 18),
          TemplatePillButton(
            label: t(WorkshopAdminKeys.newTemplate),
            icon: Icons.add,
            onPressed: onCreate,
          ),
        ],
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.onClear});
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final t = UiStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: ws.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ws.border),
      ),
      child: Column(
        children: [
          Text(
            t(WorkshopAdminKeys.noResults),
            style: ws.body.copyWith(color: ws.ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          TemplatePillButton(
            label: t(WorkshopAdminKeys.jobsClearFilters),
            variant: TemplatePillVariant.outline,
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}

class _IndexError extends StatelessWidget {
  const _IndexError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final t = UiStrings.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 34, 24, 34),
      decoration: BoxDecoration(
        color: ws.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ws.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.priority_high_rounded, size: 20, color: ws.danger),
          const SizedBox(height: 12),
          Text(
            t(WorkshopAdminKeys.error),
            style: ws.sectionTitle.copyWith(color: ws.ink),
          ),
          const SizedBox(height: 6),
          Text(
            t(WorkshopAdminKeys.commonLoadFailed),
            style: ws.body.copyWith(color: ws.muted),
          ),
          const SizedBox(height: 16),
          TemplatePillButton(
            label: t(WorkshopAdminKeys.retryAction),
            icon: Icons.refresh,
            variant: TemplatePillVariant.outline,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

class _IndexSkeleton extends StatefulWidget {
  const _IndexSkeleton();

  @override
  State<_IndexSkeleton> createState() => _IndexSkeletonState();
}

class _IndexSkeletonState extends State<_IndexSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pulse.duration = const Duration(milliseconds: 1100);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 0.55;
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: ws.border,
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );
    return FadeTransition(
      opacity: Tween<double>(
        begin: 0.42,
        end: 0.95,
      ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Row(children: [bar(240, 26), const Spacer(), bar(128, 42)]),
          const SizedBox(height: 22),
          bar(360, 46),
          const SizedBox(height: 14),
          Row(children: [bar(56, 32), const SizedBox(width: 8), bar(96, 32)]),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: ws.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: ws.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < 6; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      16,
                      14,
                      16,
                      14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: ws.border,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(child: bar(220, 12)),
                        bar(72, 22),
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
}

class _ScopePill extends StatelessWidget {
  const _ScopePill({required this.isPlatform});

  final bool isPlatform;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final t = UiStrings.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isPlatform ? ws.accentSoft : ws.canvas,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isPlatform
              ? ws.accent.withValues(alpha: 0.35)
              : ws.border,
        ),
      ),
      child: Text(
        isPlatform ? 'Platform' : t(WorkshopAdminKeys.workshop),
        style: ws.meta.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: isPlatform ? ws.accent : ws.muted,
        ),
      ),
    );
  }
}
