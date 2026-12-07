import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit_controls.dart';
import 'package:technician_app/src/ui/pit_theme.dart';
import 'package:technician_app/src/ui/pit_tokens.dart';

class PitNavItem {
  const PitNavItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.activeIcon,
    this.selected = false,
    this.badgeCount = 0,
    this.badgeTone = PitTone.warning,
  });

  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final VoidCallback onTap;
  final bool selected;
  final int badgeCount;
  final PitTone badgeTone;
}

class PitBadge extends StatelessWidget {
  const PitBadge({
    required this.count,
    this.tone = PitTone.warning,
    super.key,
  });

  final int count;
  final PitTone tone;

  static const double _minHeight = 16;
  static const double _fontSize = 10;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final pit = context.pit;
    final (fg, _) = pit.tones.pair(tone);
    final label = count > 9 ? '9+' : '$count';

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        constraints: const BoxConstraints(
          minWidth: _minHeight,
          minHeight: _minHeight,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: fg,
          borderRadius: BorderRadius.circular(pit.radius.pill),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: pit.type.eyebrow.copyWith(
            fontSize: _fontSize,
            letterSpacing: 0,
            color: pit.colors.onAccent,
          ),
        ),
      ),
    );
  }
}

class _NavIconPill extends StatelessWidget {
  const _NavIconPill({required this.item});

  final PitNavItem item;

  static const double _pillWidth = 64;
  static const double _pillHeight = 28;
  static const double _iconSize = 22;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final iconData = item.selected ? (item.activeIcon ?? item.icon) : item.icon;
    return Container(
      width: _pillWidth,
      height: _pillHeight,
      decoration: BoxDecoration(
        color: item.selected ? pit.colors.accentSubtle : null,
        borderRadius: BorderRadius.circular(pit.radius.pill),
      ),
      alignment: Alignment.center,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            iconData,
            size: _iconSize,
            color: item.selected ? pit.colors.accent : pit.colors.ink2,
          ),
          if (item.badgeCount > 0)
            PositionedDirectional(
              end: -10,
              top: -4,
              child: PitBadge(count: item.badgeCount, tone: item.badgeTone),
            ),
        ],
      ),
    );
  }
}

class PitDock extends StatelessWidget {
  const PitDock({required this.items, super.key});

  final List<PitNavItem> items;

  static const double _labelSize = 11.5;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Container(
      decoration: BoxDecoration(
        color: pit.colors.surface,
        border: Border(top: BorderSide(color: pit.colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: pit.sizes.dock,
          child: Row(
            children: [
              for (final item in items)
                Expanded(
                  child: PitPress(
                    onTap: item.onTap,
                    selected: item.selected,
                    semanticLabel: item.badgeCount > 0
                        ? '${item.label}, ${item.badgeCount}'
                        : item.label,
                    radius: pit.radius.control,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: pit.sizes.iconTarget),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _NavIconPill(item: item),
                          SizedBox(height: pit.space.s4),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: pit.type.eyebrow.copyWith(
                              fontSize: _labelSize,
                              letterSpacing: 0,
                              color: item.selected
                                  ? pit.colors.accent
                                  : pit.colors.ink2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class PitRail extends StatelessWidget {
  const PitRail({required this.items, super.key});

  final List<PitNavItem> items;

  static const double _labelSize = 10.5;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Container(
      width: PitTokens.widthRail,
      decoration: BoxDecoration(
        color: pit.colors.surface,
        border: BorderDirectional(end: BorderSide(color: pit.colors.border)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            SizedBox(height: pit.space.s16),
            for (final item in items) ...[
              PitPress(
                onTap: item.onTap,
                selected: item.selected,
                semanticLabel: item.badgeCount > 0
                    ? '${item.label}, ${item.badgeCount}'
                    : item.label,
                radius: pit.radius.control,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: pit.sizes.iconTarget,
                    minHeight: pit.sizes.iconTarget,
                  ),
                  child: Padding(
                    padding: EdgeInsetsDirectional.symmetric(
                      vertical: pit.space.s8,
                      horizontal: pit.space.s4,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _NavIconPill(item: item),
                        SizedBox(height: pit.space.s4),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: pit.type.eyebrow.copyWith(
                            fontSize: _labelSize,
                            letterSpacing: 0,
                            color: item.selected
                                ? pit.colors.accent
                                : pit.colors.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: pit.space.s8),
            ],
          ],
        ),
      ),
    );
  }
}
