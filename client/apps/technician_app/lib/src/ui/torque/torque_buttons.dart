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

  // Family variant colours (platform PtButton): primary = emerald,
  // tonal = accentSoft wash, danger = soft red, ghost = outlined ink.
  (Color, Color, Color?) _colors() {
    return switch (widget.variant) {
      TorqueButtonVariant.primary => (
        TorquePalette.accent,
        TorquePalette.onAccent,
        TorquePalette.accentHover,
      ),
      TorqueButtonVariant.danger => (
        TorquePalette.dangerSoft,
        TorquePalette.danger,
        null,
      ),
      TorqueButtonVariant.tonal => (
        TorquePalette.accentSoft,
        TorquePalette.accent,
        null,
      ),
      TorqueButtonVariant.ghost => (
        TorquePalette.transparent,
        TorquePalette.ink,
        null,
      ),
      TorqueButtonVariant.text => (
        TorquePalette.transparent,
        TorquePalette.accent,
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
        : (disabled ? TorquePalette.muted : fg);
    final isPrimary = widget.variant == TorqueButtonVariant.primary;
    // T3.1: primary/tonal labels wrap to 2 lines at high text scale
    // instead of ellipsising; the button grows with the text.
    final wrapLabel =
        MediaQuery.textScalerOf(context).scale(1) > 1.3 &&
        (isPrimary || widget.variant == TorqueButtonVariant.tonal);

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
            maxLines: wrapLabel ? 2 : 1,
            overflow: wrapLabel ? TextOverflow.clip : null,
            textAlign: wrapLabel ? TextAlign.center : null,
          ),
        ),
        if (widget.loading) ...[
          const SizedBox(width: TorqueTokens.s12),
          _LoadingDots(controller: _dots, color: effectiveFg),
        ],
      ],
    );

    // Family pill shape (999) with the platform emerald gradient primary
    // and a 1px inner top highlight on the primary variant.
    final button = Material(
      color: isPrimary ? TorquePalette.transparent : effectiveFill,
      shape: StadiumBorder(
        side: widget.variant == TorqueButtonVariant.ghost
            ? const BorderSide(color: TorquePalette.border)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _enabled ? widget.onPressed : null,
        splashFactory: NoSplash.splashFactory,
        highlightColor: pressedFill?.withValues(alpha: 0.25),
        customBorder: const StadiumBorder(),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: TorqueTokens.controlHeight,
          ),
          padding: wrapLabel
              ? const EdgeInsets.symmetric(
                  horizontal: TorqueTokens.s20,
                  vertical: TorqueTokens.s8,
                )
              : const EdgeInsets.symmetric(horizontal: TorqueTokens.s20),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            // Disabled primary must stay visible (pale fill), not vanish
            // with the gradient.
            color: isPrimary && disabled ? effectiveFill : null,
            gradient: isPrimary && !disabled
                ? TorquePalette.heroGradient
                : null,
            borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
            border: Border.all(
              color: _focused ? TorquePalette.focus : TorquePalette.transparent,
              width: 2,
            ),
          ),
          foregroundDecoration: isPrimary
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
                  border: const Border(
                    top: BorderSide(color: TorquePalette.primaryHighlight),
                  ),
                )
              : null,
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
    final label = tooltip;
    final button = IconButton(
      // Pointer/long-press users get the real tooltip back; its semantics are
      // excluded below so assistive tech hears the single labelled node.
      tooltip: label != null && label.isNotEmpty ? label : null,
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
    if (label == null || label.isEmpty) {
      return button;
    }
    // A real semantics label (not a tooltip-only name, S8 pre-check): the
    // outer node carries label + button role + the tap action, so assistive
    // tech announces one complete control. The IconButton (and its tooltip)
    // stays in the widget tree for pointer users but contributes no second
    // semantics node.
    return Semantics(
      label: label,
      button: true,
      enabled: onPressed != null,
      onTap: onPressed,
      excludeSemantics: true,
      child: button,
    );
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
