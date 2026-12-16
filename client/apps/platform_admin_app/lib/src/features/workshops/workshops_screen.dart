import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import 'workshop_status.dart';

/// Workshops index (`/workshops`): URL-backed search, status filters, and
/// list/grid view built from Control Room primitives.
class WorkshopsScreen extends ConsumerStatefulWidget {
  const WorkshopsScreen({
    super.key,
    this.initialQuery = '',
    this.initialStatus = '',
    this.initialView,
  });

  final String initialQuery;
  final String initialStatus;
  final String? initialView;

  @override
  ConsumerState<WorkshopsScreen> createState() => _WorkshopsScreenState();
}

class _WorkshopsScreenState extends ConsumerState<WorkshopsScreen> {
  late final TextEditingController _searchController;
  late String _query;
  late String _statusFilter;
  String? _viewMode;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery;
    _statusFilter = widget.initialStatus.trim().toUpperCase();
    _viewMode = _normalizeView(widget.initialView);
    _searchController = TextEditingController(text: _query);
  }

  @override
  void didUpdateWidget(covariant WorkshopsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery != _query) {
      _query = widget.initialQuery;
      _searchController.text = _query;
    }
    final nextStatus = widget.initialStatus.trim().toUpperCase();
    if (nextStatus != oldWidget.initialStatus.trim().toUpperCase() &&
        nextStatus != _statusFilter) {
      _statusFilter = nextStatus;
    }
    final nextView = _normalizeView(widget.initialView);
    if (nextView != _normalizeView(oldWidget.initialView) &&
        nextView != _viewMode) {
      _viewMode = nextView;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static String? _normalizeView(String? raw) {
    final lower = raw?.trim().toLowerCase();
    if (lower == 'grid' || lower == 'list') return lower;
    return null;
  }

  void _syncUrl() {
    final params = <String, String>{
      if (_query.trim().isNotEmpty) 'q': _query.trim(),
      if (_statusFilter.isNotEmpty) 'status': _statusFilter,
      'view': ?_viewMode,
    };
    final target = Uri(
      path: '/workshops',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
    try {
      context.replace(target);
    } catch (_) {
      // Standalone widget tests without a GoRouter ignore URL sync.
    }
  }

  void _setQuery(String value) {
    setState(() => _query = value);
    _syncUrl();
  }

  void _setStatus(String status) {
    setState(() => _statusFilter = status.trim().toUpperCase());
    _syncUrl();
  }

  void _setView(String view) {
    setState(() => _viewMode = view);
    _syncUrl();
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _query = '';
      _statusFilter = '';
    });
    _syncUrl();
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  List<HierarchyWorkshop> _filtered(List<HierarchyWorkshop> workshops) {
    final query = _query.trim().toLowerCase();
    return workshops
        .where((workshop) {
          if (_statusFilter.isNotEmpty &&
              workshop.status.toUpperCase() != _statusFilter) {
            return false;
          }
          if (query.isEmpty) return true;
          return workshop.name.toLowerCase().contains(query) ||
              (workshop.branchName ?? '').toLowerCase().contains(query) ||
              (workshop.contactEmail ?? '').toLowerCase().contains(query) ||
              workshop.status.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final hierarchy = ref.watch(hierarchyStateProvider);
    final canWrite =
        ref.watch(platformSubRoleProvider)?.canWritePlatform ?? false;
    final statusCatalog =
        ref.watch(statusesProvider('workshop')).value ??
        const <ReferenceRecord>[];
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final isTablet = width >= PtBreakpoints.phone;
    final hasData = hierarchy.asData?.value != null;

    return PtShell(
      currentRoute: '/workshops',
      onNavigate: _navigate,
      floatingAction: !isDesktop && hasData && canWrite
          ? PtFloatingAction(
              key: const Key('workshops-new-btn'),
              label: strings(PlatformAdminKeys.workshopsNew),
              icon: Icons.add_rounded,
              onPressed: () => _navigate('/workshops/new'),
            )
          : null,
      child: hierarchy.when(
        loading: () => _WorkshopsLoadingView(
          title: strings(PlatformAdminKeys.navWorkshops),
        ),
        error: (_, _) => Padding(
          padding: context.ptGutterInsets.add(
            const EdgeInsets.symmetric(vertical: 24),
          ),
          child: PtError(
            key: const Key('workshops-error-card'),
            message: strings(CommonKeys.stateError),
            retryLabel: strings(PlatformAdminKeys.dashboardInsightsRetry),
            onRetry: () => ref.invalidate(hierarchyStateProvider),
          ),
        ),
        data: (response) {
          final workshops = response.workshops;
          final activeCount = workshops
              .where((w) => w.status.toUpperCase() == 'ACTIVE')
              .length;
          final filtered = _filtered(workshops);
          final isGrid = _viewMode == 'grid';
          final hasFilters =
              _query.trim().isNotEmpty || _statusFilter.isNotEmpty;

          final catalogCodes = <String>[
            for (final rec in [
              ...statusCatalog,
            ]..sort((a, b) => a.order.compareTo(b.order)))
              rec.code.toUpperCase(),
          ];
          final extraCodes = (<String>{
            for (final w in workshops)
              if (!catalogCodes.contains(w.status.toUpperCase()))
                w.status.toUpperCase(),
          }).toList()..sort();
          final statuses = <String>[...catalogCodes, ...extraCodes];

          final bottomPad = isDesktop ? 32.0 : 96.0;

          return SingleChildScrollView(
            padding: context.ptGutterInsets.add(
              EdgeInsets.only(top: 24, bottom: bottomPad),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _WorkshopsHeader(
                  title: strings(PlatformAdminKeys.navWorkshops),
                  subtitle: _workshopsSubtitle(
                    strings,
                    total: workshops.length,
                    active: activeCount,
                  ),
                  primaryAction: isDesktop && canWrite
                      ? PtButton(
                          key: const Key('workshops-new-btn'),
                          label: strings(PlatformAdminKeys.workshopsNew),
                          icon: Icons.add_rounded,
                          onPressed: () => _navigate('/workshops/new'),
                        )
                      : null,
                ),
                const SizedBox(height: 16),
                _WorkshopsToolbar(
                  strings: strings,
                  searchController: _searchController,
                  query: _query,
                  statuses: statuses,
                  statusCatalog: statusCatalog,
                  statusFilter: _statusFilter,
                  isGrid: isGrid,
                  onSearchChanged: _setQuery,
                  onClearSearch: () {
                    _searchController.clear();
                    _setQuery('');
                  },
                  onStatusChanged: _setStatus,
                  onViewChanged: _setView,
                ),
                const SizedBox(height: 16),
                if (workshops.isEmpty)
                  PtEmpty(
                    key: const Key('workshops-empty-card'),
                    icon: Icons.storefront_outlined,
                    title: strings(PlatformAdminKeys.emptyWorkshopsTitle),
                    message: strings(PlatformAdminKeys.emptyWorkshopsBody),
                    action: isDesktop && canWrite
                        ? PtButton(
                            key: const Key('workshops-empty-new-btn'),
                            label: strings(PlatformAdminKeys.workshopsNew),
                            icon: Icons.add_rounded,
                            onPressed: () => _navigate('/workshops/new'),
                          )
                        : null,
                  )
                else if (filtered.isEmpty)
                  PtEmpty(
                    key: const Key('workshops-no-results-card'),
                    icon: Icons.search_off_rounded,
                    title: strings(
                      PlatformAdminKeys.emptyWorkshopsFilteredTitle,
                    ),
                    message: strings(
                      PlatformAdminKeys.emptyWorkshopsFilteredBody,
                    ),
                    action: hasFilters
                        ? PtButton(
                            key: const Key('workshops-clear-filters-btn'),
                            label: strings(
                              PlatformAdminKeys.buttonClearFilters,
                            ),
                            variant: PtButtonVariant.tonal,
                            onPressed: _clearFilters,
                          )
                        : null,
                  )
                else if (isGrid)
                  _WorkshopsGrid(
                    columns: isDesktop ? 3 : (isTablet ? 2 : 1),
                    workshops: filtered,
                    strings: strings,
                    statusCatalog: statusCatalog,
                    onOpen: (w) => _navigate('/workshops/${w.id}'),
                  )
                else if (isDesktop)
                  _WorkshopsDesktopTable(
                    workshops: filtered,
                    strings: strings,
                    statusCatalog: statusCatalog,
                    onOpen: (w) => _navigate('/workshops/${w.id}'),
                  )
                else
                  _WorkshopsPhoneList(
                    workshops: filtered,
                    strings: strings,
                    statusCatalog: statusCatalog,
                    onOpen: (w) => _navigate('/workshops/${w.id}'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _WorkshopsHeader extends StatelessWidget {
  const _WorkshopsHeader({
    required this.title,
    required this.subtitle,
    this.primaryAction,
  });

  final String title;
  final String subtitle;
  final Widget? primaryAction;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: type.display),
        const SizedBox(height: 4),
        Text(subtitle, style: type.meta),
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleBlock),
        if (primaryAction != null) ...[
          const SizedBox(width: 16),
          primaryAction!,
        ],
      ],
    );
  }
}

class _WorkshopsToolbar extends ConsumerWidget {
  const _WorkshopsToolbar({
    required this.strings,
    required this.searchController,
    required this.query,
    required this.statuses,
    required this.statusCatalog,
    required this.statusFilter,
    required this.isGrid,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onStatusChanged,
    required this.onViewChanged,
  });

  final UiStrings strings;
  final TextEditingController searchController;
  final String query;
  final List<String> statuses;
  final List<ReferenceRecord> statusCatalog;
  final String statusFilter;
  final bool isGrid;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onViewChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.tablet;

    final searchField = SizedBox(
      height: 48,
      child: TextField(
        key: const Key('workshops-search-field'),
        controller: searchController,
        onChanged: onSearchChanged,
        style: type.body,
        decoration: InputDecoration(
          hintText: strings(PlatformAdminKeys.filterWorkshopsSearch),
          hintStyle: type.body.copyWith(color: PtPalette.muted),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: PtPalette.muted,
          ),
          suffixIcon: query.isNotEmpty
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

    final viewToggle = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ViewToggleButton(
          key: const Key('workshops-view-list'),
          icon: Icons.view_list_rounded,
          semanticLabel: strings(PlatformAdminKeys.workshopsListView),
          selected: !isGrid,
          onPressed: () => onViewChanged('list'),
        ),
        const SizedBox(width: 4),
        _ViewToggleButton(
          key: const Key('workshops-view-grid'),
          icon: Icons.grid_view_rounded,
          semanticLabel: strings(PlatformAdminKeys.workshopsGridView),
          selected: isGrid,
          onPressed: () => onViewChanged('grid'),
        ),
      ],
    );

    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _StatusFilterChip(
          key: const Key('workshops-status-ALL'),
          label: strings(CommonKeys.filterAll),
          selected: statusFilter.isEmpty,
          onTap: () => onStatusChanged(''),
        ),
        for (final status in statuses)
          _StatusFilterChip(
            key: Key('workshops-status-$status'),
            label:
                referenceStatusLabelFrom(
                  strings,
                  referenceRecordForStatus(statusCatalog, status),
                ) ??
                workshopStatusLabel(ref, status),
            selected: statusFilter == status,
            onTap: () => onStatusChanged(status),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (isWide)
              SizedBox(width: 360, child: searchField)
            else
              Expanded(child: searchField),
            if (isWide) const Spacer() else const SizedBox(width: 8),
            viewToggle,
          ],
        ),
        const SizedBox(height: 12),
        chips,
      ],
    );
  }
}

class _ViewToggleButton extends StatelessWidget {
  const _ViewToggleButton({
    required this.icon,
    required this.semanticLabel,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? PtPalette.accentSoft : PtPalette.card,
        borderRadius: BorderRadius.circular(PtShape.control),
        border: Border.all(
          color: selected ? PtPalette.accent : PtPalette.border,
        ),
      ),
      child: PtIconButton(
        icon: icon,
        semanticLabel: semanticLabel,
        color: selected ? PtPalette.accent : PtPalette.muted,
        onPressed: onPressed,
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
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

class _WorkshopsDesktopTable extends StatelessWidget {
  const _WorkshopsDesktopTable({
    required this.workshops,
    required this.strings,
    required this.statusCatalog,
    required this.onOpen,
  });

  final List<HierarchyWorkshop> workshops;
  final UiStrings strings;
  final List<ReferenceRecord> statusCatalog;
  final ValueChanged<HierarchyWorkshop> onOpen;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSurface(
      key: const Key('workshops-table'),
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
                    strings(PlatformAdminKeys.workshopsColName),
                    style: type.micro,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    strings(PlatformAdminKeys.workshopsColStatus),
                    style: type.micro,
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    strings(PlatformAdminKeys.workshopsColMembers),
                    style: type.micro,
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    strings(PlatformAdminKeys.workshopsColContact),
                    style: type.micro,
                  ),
                ),
                const SizedBox(width: 24),
              ],
            ),
          ),
          for (final workshop in workshops) ...[
            const Divider(height: 1, thickness: 1, color: PtPalette.border),
            _WorkshopDesktopRow(
              workshop: workshop,
              strings: strings,
              statusCatalog: statusCatalog,
              onTap: () => onOpen(workshop),
            ),
          ],
        ],
      ),
    );
  }
}

class _WorkshopDesktopRow extends ConsumerWidget {
  const _WorkshopDesktopRow({
    required this.workshop,
    required this.strings,
    required this.statusCatalog,
    required this.onTap,
  });

  final HierarchyWorkshop workshop;
  final UiStrings strings;
  final List<ReferenceRecord> statusCatalog;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final statusRecord = referenceRecordForStatus(
      statusCatalog,
      workshop.status,
    );
    final statusLabel =
        referenceStatusLabelFrom(strings, statusRecord) ??
        workshopStatusLabel(ref, workshop.status);
    final statusTone = ptToneFromString(statusRecord?.tone);
    final membersText = _membersSummary(strings, workshop);

    return InkWell(
      key: Key('workshop-row-${workshop.id}'),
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
                      workshop.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.cardTitle,
                    ),
                    if ((workshop.branchName ?? '').trim().isNotEmpty)
                      Text(
                        workshop.branchName!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.micro,
                      ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: PtPill(label: statusLabel, tone: statusTone),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  membersText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.meta,
                ),
              ),
              Expanded(
                flex: 3,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    (workshop.contactEmail ?? '').trim().isNotEmpty
                        ? workshop.contactEmail!.trim()
                        : '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.meta,
                  ),
                ),
              ),
              const SizedBox(
                width: 24,
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: PtPalette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkshopsPhoneList extends StatelessWidget {
  const _WorkshopsPhoneList({
    required this.workshops,
    required this.strings,
    required this.statusCatalog,
    required this.onOpen,
  });

  final List<HierarchyWorkshop> workshops;
  final UiStrings strings;
  final List<ReferenceRecord> statusCatalog;
  final ValueChanged<HierarchyWorkshop> onOpen;

  @override
  Widget build(BuildContext context) {
    return PtSurface(
      key: const Key('workshops-phone-list'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < workshops.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 1, color: PtPalette.border),
            _WorkshopPhoneRow(
              workshop: workshops[i],
              strings: strings,
              statusCatalog: statusCatalog,
              onTap: () => onOpen(workshops[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _WorkshopPhoneRow extends ConsumerWidget {
  const _WorkshopPhoneRow({
    required this.workshop,
    required this.strings,
    required this.statusCatalog,
    required this.onTap,
  });

  final HierarchyWorkshop workshop;
  final UiStrings strings;
  final List<ReferenceRecord> statusCatalog;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final statusRecord = referenceRecordForStatus(
      statusCatalog,
      workshop.status,
    );
    final statusLabel =
        referenceStatusLabelFrom(strings, statusRecord) ??
        workshopStatusLabel(ref, workshop.status);
    final statusTone = ptToneFromString(statusRecord?.tone);
    final membersText = _membersSummary(strings, workshop);
    final email = (workshop.contactEmail ?? '').trim();

    return InkWell(
      key: Key('workshop-row-${workshop.id}'),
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
                      Text(workshop.name, style: type.cardTitle),
                      if ((workshop.branchName ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(workshop.branchName!.trim(), style: type.micro),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: PtPalette.muted,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(membersText, style: type.meta),
            if (email.isNotEmpty) ...[
              const SizedBox(height: 2),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.micro,
                ),
              ),
            ],
            const SizedBox(height: 8),
            PtPill(label: statusLabel, tone: statusTone),
          ],
        ),
      ),
    );
  }
}

class _WorkshopsGrid extends StatelessWidget {
  const _WorkshopsGrid({
    required this.columns,
    required this.workshops,
    required this.strings,
    required this.statusCatalog,
    required this.onOpen,
  });

  final int columns;
  final List<HierarchyWorkshop> workshops;
  final UiStrings strings;
  final List<ReferenceRecord> statusCatalog;
  final ValueChanged<HierarchyWorkshop> onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = <List<HierarchyWorkshop>>[];
    for (var i = 0; i < workshops.length; i += columns) {
      final end = i + columns > workshops.length
          ? workshops.length
          : i + columns;
      rows.add(workshops.sublist(i, end));
    }

    return Column(
      key: const Key('workshops-grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) const SizedBox(width: 16),
                Expanded(
                  child: c < rows[r].length
                      ? _WorkshopGridCard(
                          workshop: rows[r][c],
                          strings: strings,
                          statusCatalog: statusCatalog,
                          onTap: () => onOpen(rows[r][c]),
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

class _WorkshopGridCard extends ConsumerWidget {
  const _WorkshopGridCard({
    required this.workshop,
    required this.strings,
    required this.statusCatalog,
    required this.onTap,
  });

  final HierarchyWorkshop workshop;
  final UiStrings strings;
  final List<ReferenceRecord> statusCatalog;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final statusRecord = referenceRecordForStatus(
      statusCatalog,
      workshop.status,
    );
    final statusLabel =
        referenceStatusLabelFrom(strings, statusRecord) ??
        workshopStatusLabel(ref, workshop.status);
    final statusTone = ptToneFromString(statusRecord?.tone);
    final membersText = _membersSummary(strings, workshop);
    final email = (workshop.contactEmail ?? '').trim();

    return PtSurface(
      key: Key('workshop-card-${workshop.id}'),
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PtShape.card),
        child: Padding(
          padding: const EdgeInsets.all(20),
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
                          workshop.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.cardTitle,
                        ),
                        if ((workshop.branchName ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            workshop.branchName!.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.micro,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: PtPalette.muted,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PtPill(label: statusLabel, tone: statusTone),
              const SizedBox(height: 12),
              Text(membersText, style: type.meta),
              if (email.isNotEmpty) ...[
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.micro,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkshopsLoadingView extends StatelessWidget {
  const _WorkshopsLoadingView({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return SingleChildScrollView(
      key: const Key('workshops-loading'),
      padding: context.ptGutterInsets.add(
        const EdgeInsets.symmetric(vertical: 24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: type.display),
          const SizedBox(height: 16),
          const PtSkeleton(height: 48, radius: PtShape.field),
          const SizedBox(height: 16),
          const PtSurface(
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
          ),
        ],
      ),
    );
  }
}

String _countLabel(
  UiStrings strings,
  int count,
  UiMessageKey one,
  UiMessageKey many,
) {
  return strings(count == 1 ? one : many, {'count': '$count'});
}

String _workshopsSubtitle(
  UiStrings strings, {
  required int total,
  required int active,
}) {
  final totalLabel = _countLabel(
    strings,
    total,
    PlatformAdminKeys.workshopsCountOne,
    PlatformAdminKeys.workshopsCountMany,
  );
  final activeLabel = _countLabel(
    strings,
    active,
    PlatformAdminKeys.workshopsActiveOne,
    PlatformAdminKeys.workshopsActiveMany,
  );
  return '$totalLabel · $activeLabel';
}

String _membersSummary(UiStrings strings, HierarchyWorkshop workshop) {
  final admins = _countLabel(
    strings,
    workshop.admins.length,
    PlatformAdminKeys.membersAdminsOne,
    PlatformAdminKeys.membersAdminsMany,
  );
  final techs = _countLabel(
    strings,
    workshop.technicians.length,
    PlatformAdminKeys.membersTechniciansOne,
    PlatformAdminKeys.membersTechniciansMany,
  );
  final pending = _countLabel(
    strings,
    workshop.pendingInvitations.length,
    PlatformAdminKeys.membersPendingOne,
    PlatformAdminKeys.membersPendingMany,
  );
  return '$admins · $techs · $pending';
}
