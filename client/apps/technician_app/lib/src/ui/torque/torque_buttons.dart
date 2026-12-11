import 'package:flutter/material.dart';

import 'torque_palette.dart';
import 'torque_tokens.dart';

enum TorqueButtonVariant { primary, tonal, ghost, danger, text }

/// 56 px button. Primary = signal amber (the one needs-you colour);
/// loading disables and swaps the label glyphs for animated dots
/// (no CircularProgressIndicator in the Torque kit).
class TorqueButton extends StatefulWidget {
  const TorqueButton({
    required this.label,
    this.onPressed,
    this.variant = TorqueButtonVariant.primary,
    this.loading = false,
    this.expand = false,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final TorqueButtonVariant variant;
  final bool loading;
  final bool expand;
  final IconData? icon;

  @override
  State<TorqueButton> createState() => _TorqueButtonState();
}

class _TorqueButtonState extends State<TorqueButton>
    with SingleTickerProviderStateMixin {
  bool _focused = false;
  AnimationController? _dots;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.loading) _startDots();
  }

  @override
  void didUpdateWidget(TorqueButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading && !oldWidget.loading) _startDots();
    if (!widget.loading && oldWidget.loading) _stopDots();
  }

  void _startDots() {
    _dots ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (!MediaQuery.disableAnimationsOf(context)) _dots!.repeat();
  }

  void _stopDots() {
    _dots?.stop();
    _dots?.dispose();
    _dots = null;
  }

  @override
  void dispose() {
    _dots?.dispose();
    super.dispose();
  }

  (Color, Color, Color?) _colors() {
    return switch (widget.variant) {
      TorqueButtonVariant.primary => (
        TorquePalette.signal,
        TorquePalette.onSignal,
        TorquePalette.signalStrong,
      ),
      TorqueButtonVariant.danger => (
        TorquePalette.danger,
        TorquePalette.onDanger,
        null,
      ),
      TorqueButtonVariant.tonal => (
        TorquePalette.surfaceSunken,
        TorquePalette.ink,
        null,
      ),
      TorqueButtonVariant.ghost => (
        TorquePalette.transparent,
        TorquePalette.ink,
        null,
      ),
      TorqueButtonVariant.text => (
        TorquePalette.transparent,
        TorquePalette.signalStrong,
        null,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final (fill, fg, pressedFill) = _colors();
    final disabled = !_enabled;
    final effectiveFill = disabled
        ? (widget.variant == TorqueButtonVariant.primary ||
                  widget.variant == TorqueButtonVariant.danger
              ? fill.withValues(alpha: 0.45)
              : TorquePalette.surfaceSunken)
        : fill;
    final effectiveFg = disabled && effectiveFill != TorquePalette.surfaceSunken
        ? fg.withValues(alpha: 0.75)
        : (disabled ? TorquePalette.ink3 : fg);

    final labelWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.icon != null && !widget.loading) ...[
          Icon(widget.icon, size: 20, color: effectiveFg),
          const SizedBox(width: TorqueTokens.s8),
        ],
        Flexible(
          child: Text(
            widget.label,
            style: type.button.copyWith(color: effectiveFg),
            maxLines: 1,
          ),
        ),
        if (widget.loading) ...[
          const SizedBox(width: TorqueTokens.s12),
          _LoadingDots(controller: _dots, color: effectiveFg),
        ],
      ],
    );

    final button = Material(
      color: effectiveFill,
      borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
      child: InkWell(
        onTap: _enabled ? widget.onPressed : null,
        splashFactory: NoSplash.splashFactory,
        highlightColor: pressedFill?.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
        child: Container(
          height: TorqueTokens.controlHeight,
          padding: const EdgeInsets.symmetric(horizontal: TorqueTokens.s20),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
            border: Border.all(
              color: _focused ? TorquePalette.focus : TorquePalette.transparent,
              width: 2,
            ),
          ),
          child: labelWidget,
        ),
      ),
    );

    return Focus(
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: widget.expand
          ? SizedBox(width: double.infinity, child: button)
          : button,
    );
  }
}

class _LoadingDots extends StatelessWidget {
  const _LoadingDots({this.controller, required this.color});

  final AnimationController? controller;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (controller == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 0; i < 3; i++) _dot(0.5)],
      );
    }
    return AnimatedBuilder(
      animation: controller!,
      builder: (context, _) {
        final t = controller!.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              _dot(0.35 + 0.65 * (((t * 3 - i) % 1.0 + 1.0) % 1.0)),
          ],
        );
      },
    );
  }

  Widget _dot(double opacity) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: opacity),
      ),
    ),
  );
}

/// 48 px icon button with tooltip + semantics label.
class TorqueIconButton extends StatelessWidget {
  const TorqueIconButton({
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.color,
    this.iconSize = 24,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? TorquePalette.ink;
    final button = IconButton(
      icon: Icon(icon, size: iconSize, color: fg),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size(
          TorqueTokens.iconButtonSize,
          TorqueTokens.iconButtonSize,
        ),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: fg,
        disabledForegroundColor: TorquePalette.ink3,
        focusColor: TorquePalette.signalSoft,
        hoverColor: TorquePalette.surfaceSunken,
        highlightColor: TorquePalette.transparent,
        backgroundColor: TorquePalette.transparent,
        surfaceTintColor: TorquePalette.transparent,
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Segmented control: 48 px options on a sunken track; selected = surface.
class TorqueSegmented<T> extends StatelessWidget {
  const TorqueSegmented({
    required this.options,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: TorquePalette.surfaceSunken,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (optionValue, label) in options)
            Flexible(
              child: Material(
                color: optionValue == value
                    ? TorquePalette.surface
                    : TorquePalette.transparent,
                borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
                child: InkWell(
                  onTap: () => onChanged(optionValue),
                  borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
                  child: Container(
                    height: TorqueTokens.iconButtonSize,
                    padding: const EdgeInsets.symmetric(
                      horizontal: TorqueTokens.s16,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: type.button.copyWith(
                        color: optionValue == value
                            ? TorquePalette.ink
                            : TorquePalette.ink2,
                      ),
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
