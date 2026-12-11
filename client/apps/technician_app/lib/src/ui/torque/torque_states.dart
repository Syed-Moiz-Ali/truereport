import 'package:flutter/material.dart';

import 'torque_buttons.dart';
import 'torque_palette.dart';
import 'torque_tokens.dart';

enum TorqueBannerTone { info, signal, danger }

/// Inline state banner (offline notice, mapped API errors). Info = neutral
/// sunken; signal = amber wash; danger = red wash.
class TorqueBanner extends StatelessWidget {
  const TorqueBanner({
    required this.message,
    this.tone = TorqueBannerTone.info,
    this.icon,
    this.action,
    super.key,
  });

  final String message;
  final TorqueBannerTone tone;
  final IconData? icon;

  /// Optional trailing action (e.g. "Use suggestion" on item sheets).
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final (fg, bg, defaultIcon) = switch (tone) {
      TorqueBannerTone.info => (
        TorquePalette.ink,
        TorquePalette.surfaceSunken,
        Icons.info_outline,
      ),
      TorqueBannerTone.signal => (
        TorquePalette.signalStrong,
        TorquePalette.signalSoft,
        Icons.cloud_off_outlined,
      ),
      TorqueBannerTone.danger => (
        TorquePalette.danger,
        TorquePalette.dangerSoft,
        Icons.error_outline,
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? defaultIcon, size: 20, color: fg),
          const SizedBox(width: TorqueTokens.s8),
          Expanded(
            child: Text(
              message,
              style: type.bodySm.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: TorqueTokens.s8),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Centered empty state: icon, title, optional message, optional action.
class TorqueEmpty extends StatelessWidget {
  const TorqueEmpty({
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
    super.key,
  });

  final String title;
  final String? message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(TorqueTokens.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: TorquePalette.ink3),
            const SizedBox(height: TorqueTokens.s16),
            Text(title, style: type.section, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: TorqueTokens.s8),
              Text(
                message!,
                style: type.body.copyWith(color: TorquePalette.ink2),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: TorqueTokens.s20),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Error panel with retry. Safe under 200% text: the retry stays ≥56 px.
class TorqueError extends StatelessWidget {
  const TorqueError({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
    super.key,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(TorqueTokens.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 44,
              color: TorquePalette.danger,
            ),
            const SizedBox(height: TorqueTokens.s16),
            Text(
              message,
              style: type.body.copyWith(color: TorquePalette.ink2),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: TorqueTokens.s20),
            TorqueButton(
              label: retryLabel,
              variant: TorqueButtonVariant.tonal,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

/// Pulsing placeholder block (reduced-motion: static).
class TorqueSkeleton extends StatefulWidget {
  const TorqueSkeleton({
    this.height = 56,
    this.width,
    this.radius = TorqueTokens.radiusControl,
    super.key,
  });

  final double height;
  final double? width;
  final double radius;

  @override
  State<TorqueSkeleton> createState() => _TorqueSkeletonState();
}

class _TorqueSkeletonState extends State<TorqueSkeleton>
    with SingleTickerProviderStateMixin {
  AnimationController? _pulse;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context)) {
      _pulse = AnimationController(
        vsync: this,
        duration: TorqueTokens.motionSlow,
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final block = Container(
      height: widget.height,
      width: widget.width ?? double.infinity,
      decoration: BoxDecoration(
        color: TorquePalette.surfaceSunken,
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    );
    if (_pulse == null) return block;
    return AnimatedBuilder(
      animation: _pulse!,
      builder: (context, child) {
        final t = _pulse!.value;
        return Opacity(opacity: 0.55 + 0.45 * t, child: child);
      },
      child: block,
    );
  }
}

/// Determinate progress instrument: bar, or a segmented variant for
/// job/summary progress. Fill is signal amber unless [done] (green)
/// or [fillColor] overrides. [segmentTotal] defaults to the legacy
/// 30 segments; pass the item total so filled segments read exactly
/// "N of M" (T6 A1).
class TorqueProgress extends StatelessWidget {
  const TorqueProgress({
    required this.value,
    this.segments = false,
    this.done = false,
    this.segmentTotal = segmentCount,
    this.fillColor,
    super.key,
  });

  final double value;
  final bool segments;
  final bool done;

  /// Number of segments in segmented mode (legacy default 30).
  final int segmentTotal;

  /// Fill override (e.g. emerald accent for assessed progress).
  final Color? fillColor;

  static const int segmentCount = 30;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    final fill =
        fillColor ?? (done ? TorquePalette.done : TorquePalette.signal);
    if (!segments) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
        child: SizedBox(
          height: 6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: TorquePalette.surfaceSunken),
              FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: clamped,
                child: ColoredBox(color: fill),
              ),
            ],
          ),
        ),
      );
    }
    final total = segmentTotal < 1 ? 1 : segmentTotal;
    final filled = (clamped * total).round();
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: i < filled ? fill : TorquePalette.surfaceSunken,
                borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Modal rule: centered dialog at ≥600 px, bottom sheet below it.
/// The builder returns content; chrome (radius, padding, grabber on
/// sheets) is applied here.
Future<T?> showTorqueModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  if (MediaQuery.sizeOf(context).width >= TorqueTokens.bpMedium) {
    return showDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      barrierColor: TorquePalette.scrim,
      builder: (dialogContext) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.85,
          ),
          child: Material(
            color: TorquePalette.surface,
            elevation: 8,
            shadowColor: TorquePalette.ink.withValues(alpha: 0.14),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
              side: const BorderSide(color: TorquePalette.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(TorqueTokens.s24),
              child: builder(dialogContext),
            ),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: isDismissible,
    backgroundColor: TorquePalette.transparent,
    barrierColor: TorquePalette.scrim,
    builder: (sheetContext) => Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(TorqueTokens.radiusSheet),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: TorqueTokens.s8),
            Container(
              width: TorqueTokens.sheetGrabberWidth,
              height: TorqueTokens.sheetGrabberHeight,
              decoration: BoxDecoration(
                color: TorquePalette.borderStrong,
                borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
              ),
            ),
            // Bounded builder (no outer scroll wrapper): builders that need
            // scrolling own a scroll view; pinned footers stay visible.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  TorqueTokens.s20,
                  TorqueTokens.s16,
                  TorqueTokens.s20,
                  TorqueTokens.s24,
                ),
                child: builder(sheetContext),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
