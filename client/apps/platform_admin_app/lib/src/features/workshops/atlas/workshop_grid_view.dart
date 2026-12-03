import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../../platform_models.dart';
import '../../../platform_theme.dart';
import '../workshop_status.dart';
import 'atlas_ui.dart';
import 'workshop_record_parts.dart';

/// Unified search + status filter toolbar for the Workshops Grid view.
class WorkshopGridToolbar extends ConsumerWidget {
  const WorkshopGridToolbar({
    super.key,
    required this.strings,
    required this.searchController,
    required this.statuses,
    required this.statusFilter,
    required this.resultCount,
    required this.onSearchChanged,
    required this.onStatusChanged,
    required this.onClearFilters,
    required this.hasFilters,
  });

  final UiStrings strings;
  final TextEditingController searchController;
  final List<String> statuses;
  final String statusFilter;
  final int resultCount;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onStatusChanged;
  final VoidCallback onClearFilters;
  final bool hasFilters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: PtTheme.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PtTheme.border),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 320,
            child: AtlasSearchField(
              controller: searchController,
              hint: strings(PlatformAdminKeys.filterWorkshopsSearch),
              onChanged: onSearchChanged,
            ),
          ),
          _StatusChip(
            label: strings(CommonKeys.filterAll),
            selected: statusFilter.isEmpty,
            onTap: () => onStatusChanged(''),
          ),
          for (final status in statuses)
            _StatusChip(
              label: workshopStatusLabel(ref, status),
              selected: statusFilter == status,
              onTap: () => onStatusChanged(status),
            ),
          if (hasFilters)
            TextButton.icon(
              onPressed: onClearFilters,
              icon: const Icon(Icons.close_rounded, size: 15),
              label: Text(strings(PlatformAdminKeys.buttonClearFilters)),
              style: TextButton.styleFrom(foregroundColor: PtTheme.muted),
            ),
          Text(
            strings(PlatformAdminKeys.pageWorkshopsResultCount, {
              'count': resultCount,
            }),
            style: Atlas.text(12, weight: FontWeight.w600, color: PtTheme.muted),
          ),
        ],
      ),
    );
  }
}

/// Responsive 1/2/3-column grid of Workshop cards with staff breakdown & quick actions.
class WorkshopGrid extends StatelessWidget {
  const WorkshopGrid({
    super.key,
    required this.columns,
    required this.workshops,
    required this.strings,
    required this.onOpen,
    required this.onEdit,
    required this.onToggleStatus,
  });

  final int columns;
  final List<HierarchyWorkshop> workshops;
  final UiStrings strings;
  final ValueChanged<HierarchyWorkshop> onOpen;
  final ValueChanged<HierarchyWorkshop> onEdit;
  final ValueChanged<HierarchyWorkshop> onToggleStatus;

  @override
  Widget build(BuildContext context) {
    final rows = <List<HierarchyWorkshop>>[];
    for (var i = 0; i < workshops.length; i += columns) {
      rows.add(
        workshops.sublist(
          i,
          i + columns > workshops.length ? workshops.length : i + columns,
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
                      ? _WorkshopGridCard(
                          workshop: rows[r][c],
                          strings: strings,
                          onOpen: () => onOpen(rows[r][c]),
                          onEdit: () => onEdit(rows[r][c]),
                          onToggleStatus: () => onToggleStatus(rows[r][c]),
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

class _WorkshopGridCard extends ConsumerStatefulWidget {
  const _WorkshopGridCard({
    required this.workshop,
    required this.strings,
    required this.onOpen,
    required this.onEdit,
    required this.onToggleStatus,
  });

  final HierarchyWorkshop workshop;
  final UiStrings strings;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onToggleStatus;

  @override
  ConsumerState<_WorkshopGridCard> createState() => _WorkshopGridCardState();
}

class _WorkshopGridCardState extends ConsumerState<_WorkshopGridCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final w = widget.workshop;
    final isActive = w.status.toUpperCase() == 'ACTIVE';
    final subtitle = (w.branchName ?? '').trim().isNotEmpty
        ? w.branchName!.trim()
        : ((w.contactEmail ?? '').trim().isNotEmpty
              ? w.contactEmail!.trim()
              : '—');
    final totalStaff = workshopStaffTotal(w);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: PtTheme.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? PtTheme.deepGreen.withValues(alpha: 0.45)
                : PtTheme.border,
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
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AtlasMonogram(name: w.name, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            w.name,
                            style: Atlas.text(
                              15,
                              weight: FontWeight.w700,
                              color: PtTheme.ink,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: Atlas.text(12, color: PtTheme.muted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AtlasPill(
                      label: workshopStatusLabel(ref, w.status),
                      tone: workshopTone(w.status),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatPill(
                      icon: Icons.badge_outlined,
                      label: '${w.admins.length} admins',
                      color: PtTheme.ink,
                    ),
                    _StatPill(
                      icon: Icons.engineering_outlined,
                      label: '${w.technicians.length} techs',
                      color: PtTheme.deepGreen,
                    ),
                    if (w.pendingInvitations.isNotEmpty)
                      _StatPill(
                        icon: Icons.mail_outline_rounded,
                        label: '${w.pendingInvitations.length} pending',
                        color: PtTheme.amber,
                      ),
                    _StatPill(
                      icon: w.autoSyncMasterCatalog
                          ? Icons.sync_rounded
                          : Icons.sync_disabled_rounded,
                      label: w.autoSyncMasterCatalog ? 'Auto-sync' : 'Manual',
                      color: w.autoSyncMasterCatalog
                          ? PtTheme.deepGreen
                          : PtTheme.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(height: 1, color: PtTheme.border),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      '$totalStaff staff',
                      style: Atlas.text(
                        11.5,
                        weight: FontWeight.w600,
                        color: PtTheme.muted,
                        tabular: true,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: widget.strings(CommonKeys.buttonEdit),
                      onPressed: widget.onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      color: PtTheme.muted,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                    IconButton(
                      tooltip: widget.strings(
                        isActive
                            ? PlatformAdminKeys.buttonWorkshopDeactivate
                            : PlatformAdminKeys.buttonWorkshopReactivate,
                      ),
                      onPressed: widget.onToggleStatus,
                      icon: Icon(
                        isActive
                            ? Icons.pause_circle_outline_rounded
                            : Icons.play_circle_outline_rounded,
                        size: 18,
                      ),
                      color: isActive ? PtTheme.amber : PtTheme.deepGreen,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                    const SizedBox(width: 4),
                    TextButton(
                      onPressed: widget.onOpen,
                      style: TextButton.styleFrom(
                        foregroundColor: PtTheme.deepGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 30),
                      ),
                      child: const Text('Open'),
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

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: Atlas.text(
              11,
              weight: FontWeight.w600,
              color: color,
              tabular: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}
