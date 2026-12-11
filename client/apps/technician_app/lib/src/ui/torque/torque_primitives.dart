import 'package:flutter/material.dart';

import 'torque_palette.dart';
import 'torque_tokens.dart';

/// Torque card surface: white card, hairline border + lift1 shadow,
/// card radius (20) by default. Variants: plain (transparent, no border),
/// sunken (well fill).
class TorqueSurface extends StatelessWidget {
  const TorqueSurface({
    this.variant = TorqueSurfaceVariant.card,
    this.padding,
    this.radius,
    this.child,
    super.key,
  });

  final TorqueSurfaceVariant variant;
  final EdgeInsetsGeometry? padding;
  final double? radius;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius ?? TorqueTokens.radiusCard);
    final (fill, border) = switch (variant) {
      TorqueSurfaceVariant.card => (
        TorquePalette.surface,
        Border.all(color: TorquePalette.border),
      ),
      TorqueSurfaceVariant.plain => (TorquePalette.transparent, null),
      TorqueSurfaceVariant.sunken => (
        TorquePalette.surfaceSunken,
        Border.all(color: TorquePalette.border),
      ),
    };
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        border: border,
        borderRadius: r,
        boxShadow: variant == TorqueSurfaceVariant.card
            ? TorquePalette.lift1
            : null,
      ),
      child: child,
    );
  }
}

enum TorqueSurfaceVariant { card, plain, sunken }

/// 60 px glove row: leading slot, title/subtitle, trailing slot. Whole row
/// is the tap target when [onTap] is set.
class TorqueRow extends StatelessWidget {
  const TorqueRow({
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.minHeight = TorqueTokens.rowHeight,
    super.key,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: TorqueTokens.s16,
          vertical: TorqueTokens.s8,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: TorqueTokens.s12),
            ],
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: type.section, maxLines: 2),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: type.bodySm.copyWith(color: TorquePalette.ink2),
                      maxLines: 2,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: TorqueTokens.s12),
              trailing!,
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return content;
    return Material(
      color: TorquePalette.transparent,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

enum TorquePillTone { neutral, signal, done, danger }

/// Status pill: soft wash + strong foreground, tabular numerals.
class TorquePill extends StatelessWidget {
  const TorquePill({
    required this.label,
    this.tone = TorquePillTone.neutral,
    this.showDot = true,
    super.key,
  });

  final String label;
  final TorquePillTone tone;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final (fg, bg) = switch (tone) {
      TorquePillTone.neutral => (
        TorquePalette.ink2,
        TorquePalette.surfaceSunken,
      ),
      TorquePillTone.signal => (
        TorquePalette.signalStrong,
        TorquePalette.signalSoft,
      ),
      TorquePillTone.done => (TorquePalette.done, TorquePalette.doneSoft),
      TorquePillTone.danger => (TorquePalette.danger, TorquePalette.dangerSoft),
    };
    final style = type.eyebrow.copyWith(color: fg).tabular();
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TorqueTokens.s8,
        vertical: TorqueTokens.s4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: fg),
            ),
            const SizedBox(width: TorqueTokens.s4),
          ],
          Flexible(
            child: Text(
              label,
              style: style,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
