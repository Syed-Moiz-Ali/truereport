import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Shared toolbar card for list screens: search field, Grid/List toggle,
/// and horizontal filter chips.
class WorkshopFilterToolbar extends StatelessWidget {
  const WorkshopFilterToolbar({
    required this.searchController,
    required this.searchKey,
    required this.searchHint,
    required this.onSearchChanged,
    required this.filters,
    required this.showViewToggle,
    required this.gridView,
    required this.gridTooltip,
    required this.listTooltip,
    required this.onViewModeChanged,
    super.key,
  });

  final TextEditingController searchController;
  final Key searchKey;
  final String searchHint;
  final ValueChanged<String> onSearchChanged;
  final Widget filters;
  final bool showViewToggle;
  final bool gridView;
  final String gridTooltip;
  final String listTooltip;
  final ValueChanged<bool> onViewModeChanged;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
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
          Row(
            children: [
              Expanded(
                child: WorkshopSearchField(
                  key: searchKey,
                  controller: searchController,
                  hint: searchHint,
                  semanticLabel: searchHint,
                  onChanged: onSearchChanged,
                ),
              ),
              if (showViewToggle) ...[
                const SizedBox(width: 12),
                WorkshopViewModeToggle(
                  gridView: gridView,
                  gridTooltip: gridTooltip,
                  listTooltip: listTooltip,
                  onChanged: onViewModeChanged,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          filters,
        ],
      ),
    );
  }
}

/// Grid / List segmented toggle shared by Templates, Jobs, and Staff screens.
class WorkshopViewModeToggle extends StatelessWidget {
  const WorkshopViewModeToggle({
    required this.gridView,
    required this.gridTooltip,
    required this.listTooltip,
    required this.onChanged,
    super.key,
  });

  final bool gridView;
  final String gridTooltip;
  final String listTooltip;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: ws.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ws.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(
            context,
            icon: Icons.grid_view_rounded,
            tooltip: gridTooltip,
            active: gridView,
            onTap: () => onChanged(true),
          ),
          _button(
            context,
            icon: Icons.view_list_rounded,
            tooltip: listTooltip,
            active: !gridView,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }

  Widget _button(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required bool active,
    required VoidCallback onTap,
  }) {
    final ws = context.ws;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: active ? ws.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 18, color: active ? ws.accent : ws.muted),
        ),
      ),
    );
  }
}

/// Compact pill tag for card metadata (service type, vehicle, role, etc.).
class WorkshopMetaTag extends StatelessWidget {
  const WorkshopMetaTag({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: ws.canvas,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ws.border),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ws.meta.copyWith(color: ws.muted, fontSize: 11.5),
      ),
    );
  }
}

/// Hover-highlighted card container used in grid views.
class WorkshopHoverCard extends StatefulWidget {
  const WorkshopHoverCard({
    required this.child,
    required this.onTap,
    super.key,
  });

  final Widget child;
  final VoidCallback onTap;

  @override
  State<WorkshopHoverCard> createState() => _WorkshopHoverCardState();
}

class _WorkshopHoverCardState extends State<WorkshopHoverCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            color: ws.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _hover ? ws.accent.withValues(alpha: 0.55) : ws.border,
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
