import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit_controls.dart';
import 'package:technician_app/src/ui/pit_theme.dart';
import 'package:technician_app/src/ui/pit_tokens.dart';

class PitLiveMark extends StatelessWidget {
  const PitLiveMark({
    required this.label,
    super.key,
  });

  final String label;

  static const double _dotSize = 6;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: _dotSize,
            height: _dotSize,
            decoration: BoxDecoration(
              color: pit.colors.accent,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: pit.space.s8),
          Text(
            label,
            style: pit.type.eyebrow.copyWith(color: pit.colors.ink2),
          ),
        ],
      ),
    );
  }
}

class PitStatus extends StatelessWidget {
  const PitStatus({
    required this.label,
    this.tone = PitTone.neutral,
    super.key,
  });

  final String label;
  final PitTone tone;

  static const double _dotSize = 6;
  static const double _fontSize = 11.5;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final (fg, _) = pit.tones.pair(tone);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: _dotSize,
            height: _dotSize,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          SizedBox(width: pit.space.s4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: pit.type.meta.copyWith(
                fontSize: _fontSize,
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PitMiniProgress extends StatelessWidget {
  const PitMiniProgress({
    required this.done,
    required this.total,
    this.segments = 30,
    this.height = 6,
    this.showValue = true,
    this.semanticLabel,
    super.key,
  });

  final int done;
  final int total;
  final int segments;
  final double height;
  final bool showValue;
  final String? semanticLabel;

  static const double _segWidth = 4;
  static const double _gap = 2;
  static const double _segRadius = 2;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final safeTotal = total <= 0 ? 1 : total;
    final filledCount = ((done.clamp(0, safeTotal) / safeTotal) * segments).round();

    return Semantics(
      label: semanticLabel ?? '$done of $total assessed',
      value: '$done/$total',
      excludeSemantics: true,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Wrap(
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (var i = 0; i < segments; i++)
                    Container(
                      width: _segWidth,
                      height: height,
                      decoration: BoxDecoration(
                        color: i < filledCount
                            ? pit.colors.accent
                            : pit.colors.surfaceSunken,
                        borderRadius: BorderRadius.circular(_segRadius),
                      ),
                    ),
                ],
              ),
            ),
            if (showValue) ...[
              SizedBox(width: pit.space.s8),
              Text(
                '$done/$total',
                style: pit.type.meta.copyWith(
                  color: pit.colors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PitPill extends StatelessWidget {
  const PitPill({
    required this.label,
    this.tone = PitTone.neutral,
    this.icon,
    this.dense = false,
    super.key,
  });

  final String label;
  final PitTone tone;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final (fg, bg) = pit.tones.pair(tone);
    final height = dense ? PitTokens.pillDenseHeight : PitTokens.pillHeight;

    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(minHeight: height),
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: dense ? pit.space.s8 : pit.space.s12,
          vertical: pit.space.s4,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(pit.radius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              Icon(icon, size: pit.space.s12, color: fg)
            else
              Container(
                width: pit.space.s8,
                height: pit.space.s8,
                decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
              ),
            SizedBox(width: pit.space.s4),
            Text(
              label,
              style: pit.type.meta.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PitNote extends StatelessWidget {
  const PitNote({
    required this.message,
    this.tone = PitTone.info,
    this.icon,
    this.action,
    super.key,
  });

  final String message;
  final PitTone tone;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final (fg, bg) = pit.tones.pair(tone);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: EdgeInsetsDirectional.all(pit.space.s12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(pit.radius.control),
        ),
        child: Row(
          children: [
            Icon(icon ?? Icons.info_outline, size: pit.space.s20, color: fg),
            SizedBox(width: pit.space.s12),
            Expanded(
              child: Text(
                message,
                style: pit.type.bodySm.copyWith(color: fg),
              ),
            ),
            if (action != null) ...[
              SizedBox(width: pit.space.s8),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class PitProgress extends StatelessWidget {
  const PitProgress({
    required this.value,
    this.label,
    this.valueLabel,
    this.height = PitTokens.progressDefaultHeight,
    super.key,
  });

  final double value;
  final String? label;
  final String? valueLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final clamped = value.clamp(0.0, 1.0);
    final duration = pit.motion.slow(context);

    return Semantics(
      label: label,
      value: valueLabel ?? '${(clamped * 100).round()}%',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label != null || valueLabel != null) ...[
            Row(
              children: [
                if (label != null)
                  Expanded(child: Text(label!, style: pit.type.meta)),
                if (valueLabel != null)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      valueLabel!,
                      style: pit.type.meta.copyWith(
                        color: pit.colors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: pit.space.s8),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(pit.radius.pill),
            child: Container(
              height: height,
              width: double.infinity,
              color: pit.colors.surfaceSunken,
              alignment: AlignmentDirectional.centerStart,
              child: AnimatedFractionallySizedBox(
                duration: duration,
                curve: pit.motion.enter,
                widthFactor: clamped,
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: pit.colors.accent,
                    borderRadius: BorderRadius.circular(pit.radius.pill),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PitEmpty extends StatelessWidget {
  const PitEmpty({
    required this.title,
    required this.body,
    this.action,
    super.key,
  });

  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Padding(
      padding: EdgeInsetsDirectional.all(pit.space.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: pit.type.section, textAlign: TextAlign.center),
          SizedBox(height: pit.space.s8),
          Text(
            body,
            style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[
            SizedBox(height: pit.space.s16),
            action!,
          ],
        ],
      ),
    );
  }
}

class PitError extends StatelessWidget {
  const PitError({
    required this.title,
    required this.body,
    required this.retryLabel,
    required this.onRetry,
    super.key,
  });

  final String title;
  final String body;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final (dangerFg, _) = pit.tones.pair(PitTone.danger);
    return Padding(
      padding: EdgeInsetsDirectional.all(pit.space.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: pit.space.s32, color: dangerFg),
          SizedBox(height: pit.space.s12),
          Text(title, style: pit.type.section, textAlign: TextAlign.center),
          SizedBox(height: pit.space.s8),
          Text(
            body,
            style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: pit.space.s16),
          PitButton(
            label: retryLabel,
            variant: PitButtonVariant.tonal,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

class PitSkeleton extends StatelessWidget {
  const PitSkeleton({
    this.width = double.infinity,
    this.height = PitTokens.s16,
    this.radius = PitTokens.radiusPlate,
    super.key,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: pit.colors.surfaceSunken,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
