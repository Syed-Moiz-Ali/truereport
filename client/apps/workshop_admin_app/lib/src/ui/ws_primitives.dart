import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Semantic tone shared across pills and banners.
enum WsTone { neutral, info, success, warning, danger }

/// Surface variant for [WsSurface].
enum WsSurfaceTone { card, hero, sunken }

/// Resolves [WsTone] into foreground and soft background colors from [WsPalette].
({Color fg, Color bg}) wsToneColors(WsTone tone) {
  return switch (tone) {
    WsTone.neutral => (fg: WsPalette.muted, bg: WsPalette.sunken),
    WsTone.info => (fg: WsPalette.accent, bg: WsPalette.accentSoft),
    WsTone.success => (fg: WsPalette.success, bg: WsPalette.successSoft),
    WsTone.warning => (fg: WsPalette.warning, bg: WsPalette.warningSoft),
    WsTone.danger => (fg: WsPalette.danger, bg: WsPalette.dangerSoft),
  };
}

/// Parses a reference-data tone string (`neutral`, `info`, `success`, `warning`,
/// `danger`) into [WsTone].
WsTone wsToneFromString(String? raw) {
  return switch ((raw ?? '').trim().toLowerCase()) {
    'info' => WsTone.info,
    'success' => WsTone.success,
    'warning' => WsTone.warning,
    'danger' || 'error' => WsTone.danger,
    _ => WsTone.neutral,
  };
}

/// Primary card surface: 24 px radius, soft elevation (`WsPalette.lift1`),
/// 1 px border (`WsPalette.border`), 20 phone / 24 desktop padding, and `hero`
/// or `sunken` variants.
class WsSurface extends StatelessWidget {
  const WsSurface({
    required this.child,
    this.tone = WsSurfaceTone.card,
    this.header,
    this.trailing,
    this.padding,
    super.key,
  });

  final Widget child;
  final WsSurfaceTone tone;
  final Widget? header;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final pad = padding ?? EdgeInsetsDirectional.all(context.isPhone ? 20 : 24);
    final decoration = switch (tone) {
      WsSurfaceTone.card => BoxDecoration(
        color: WsPalette.card,
        border: Border.all(color: WsPalette.border),
        borderRadius: BorderRadius.circular(WsShape.card),
        boxShadow: WsPalette.lift1,
      ),
      WsSurfaceTone.hero => BoxDecoration(
        gradient: WsPalette.heroGradient,
        borderRadius: BorderRadius.circular(WsShape.card),
        boxShadow: WsPalette.lift2,
      ),
      WsSurfaceTone.sunken => BoxDecoration(
        color: WsPalette.sunken,
        border: Border.all(color: WsPalette.border),
        borderRadius: BorderRadius.circular(WsShape.card),
      ),
    };

    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (header != null || trailing != null) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (header != null) Expanded(child: header!),
              if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            ],
          ),
          const SizedBox(height: 16),
        ],
        child,
      ],
    );

    return Container(
      decoration: decoration,
      padding: pad,
      child: tone == WsSurfaceTone.hero
          ? DefaultTextStyle.merge(
              style: const TextStyle(color: WsPalette.onAccent),
              child: IconTheme.merge(
                data: const IconThemeData(color: WsPalette.onAccent),
                child: inner,
              ),
            )
          : inner,
    );
  }
}

/// Polite live region for a changing counter.
///
/// Wraps the widget that renders the number so assistive technology hears
/// exactly one announcement (`<label>: <value>`) when it changes. The visible
/// child is excluded from semantics so the label and the value are not
/// announced a second time.
class WsLiveCounter extends StatelessWidget {
  const WsLiveCounter({
    required this.label,
    required this.value,
    required this.child,
    this.button,
    this.selected,
    super.key,
  });

  /// Localized counter label (never hardcoded English).
  final String label;

  /// The same value the child renders; an empty value means the label
  /// already carries the full message.
  final String value;

  /// Keeps an interactive counter (a filter chip) a button in the tree.
  final bool? button;

  /// Selected state of that button, when it is one.
  final bool? selected;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      button: button,
      selected: selected,
      label: value.isEmpty ? label : '$label: $value',
      excludeSemantics: true,
      child: child,
    );
  }
}

/// Hero/overview stat block: big 40 px tabular number + label.
class WsStat extends StatelessWidget {
  const WsStat({
    required this.label,
    required this.value,
    this.onHero = false,
    super.key,
  });

  final String label;
  final String value;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final isPhone = MediaQuery.sizeOf(context).width < WsBreakpoints.phone;
    final numColor = onHero ? WsPalette.onAccent : WsPalette.ink;
    final labelColor = onHero
        ? WsPalette.onAccent.withValues(alpha: 0.85)
        : WsPalette.muted;
    final numStyle = isPhone
        ? type.heroNumber.copyWith(
            fontSize: 32,
            height: 38 / 32,
            color: numColor,
          )
        : type.heroNumber.copyWith(color: numColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        WsLtrText(value, style: numStyle),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: type.meta.copyWith(color: labelColor),
        ),
      ],
    );
  }
}

/// Section header with title, optional subtitle, and optional trailing action.
class WsSectionHeader extends StatelessWidget {
  const WsSectionHeader({
    required this.title,
    this.subtitle,
    this.action,
    this.onHero = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? action;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final titleColor = onHero ? WsPalette.onAccent : WsPalette.ink;
    final subColor = onHero
        ? WsPalette.onAccent.withValues(alpha: 0.85)
        : WsPalette.muted;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: type.section.copyWith(color: titleColor)),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: type.meta.copyWith(color: subColor)),
              ],
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ],
    );
  }
}

/// Standard interactive row: 16 px hover radius, optional 40 px tinted leading
/// icon tile, 16/600 title, 13 meta, 56 px desktop / 76 px phone height, and
/// 1 px divider inset 56 px when [showDivider] is true.
class WsRowTile extends StatelessWidget {
  const WsRowTile({
    required this.title,
    this.leading,
    this.leadingIcon,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.showDivider = false,
    super.key,
  });

  final Widget? leading;
  final IconData? leadingIcon;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final minHeight = context.isPhone ? WsRow.phone : WsRow.desktop;
    final resolvedLeading =
        leading ??
        (leadingIcon != null
            ? Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: WsPalette.accentSoft,
                  borderRadius: BorderRadius.circular(WsShape.control),
                ),
                child: Icon(leadingIcon, size: 20, color: WsPalette.accent),
              )
            : null);

    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        child: Row(
          children: [
            if (resolvedLeading != null) ...[
              resolvedLeading,
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DefaultTextStyle.merge(
                    style: context.wsType.cardTitle.copyWith(
                      color: WsPalette.ink,
                    ),
                    child: title,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    DefaultTextStyle.merge(
                      style: context.wsType.meta.copyWith(
                        color: WsPalette.muted,
                      ),
                      child: subtitle!,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
      ),
    );

    final tile = onTap == null
        ? content
        : Material(
            color: selected ? WsPalette.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(WsShape.control),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(WsShape.control),
              focusColor: WsPalette.accentSoft,
              hoverColor: WsPalette.sunken,
              child: content,
            ),
          );

    if (!showDivider) {
      return tile;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tile,
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 56),
          child: Container(height: 1, color: WsPalette.border),
        ),
      ],
    );
  }
}

/// Filled tonal status/count pill: 32 px height, 999 radius, no border,
/// 6 px dot, optional leading icon.
class WsPill extends StatelessWidget {
  const WsPill({
    required this.label,
    this.tone = WsTone.neutral,
    this.showDot = true,
    this.icon,
    super.key,
  });

  final String label;
  final WsTone tone;
  final bool showDot;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = wsToneColors(tone);
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(WsShape.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: colors.fg),
            const SizedBox(width: 6),
          ] else if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: colors.fg,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.wsType.meta.copyWith(
              color: colors.fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

enum WsButtonVariant { primary, tonal, ghost, danger, dangerTonal, onHero }

/// Unified pill button: 52 phone / 48 desktop, press scale 0.99, focus ring,
/// loading and disabled states.
class WsButton extends StatefulWidget {
  const WsButton({
    required this.label,
    required this.onPressed,
    this.variant = WsButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.expand = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final WsButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  State<WsButton> createState() => _WsButtonState();
}

class _WsButtonState extends State<WsButton> {
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final height = context.isPhone ? 52.0 : 48.0;
    final enabled = widget.onPressed != null && !widget.loading;

    final (
      Color bg,
      Color fg,
      Color border,
      List<BoxShadow> shadow,
    ) = switch (widget.variant) {
      WsButtonVariant.primary => (
        enabled ? WsPalette.accent : WsPalette.track,
        enabled ? WsPalette.onAccent : WsPalette.muted,
        Colors.transparent,
        enabled && !_pressed ? WsPalette.lift1 : WsPalette.liftPressed,
      ),
      WsButtonVariant.tonal => (
        enabled ? WsPalette.accentSoft : WsPalette.sunken,
        enabled ? WsPalette.accent : WsPalette.muted,
        Colors.transparent,
        WsPalette.liftPressed,
      ),
      WsButtonVariant.ghost => (
        Colors.transparent,
        enabled ? WsPalette.ink : WsPalette.muted,
        WsPalette.border,
        WsPalette.liftPressed,
      ),
      WsButtonVariant.danger => (
        enabled ? WsPalette.danger : WsPalette.track,
        enabled ? WsPalette.onAccent : WsPalette.muted,
        Colors.transparent,
        WsPalette.liftPressed,
      ),
      WsButtonVariant.dangerTonal => (
        enabled ? WsPalette.dangerSoft : WsPalette.sunken,
        enabled ? WsPalette.danger : WsPalette.muted,
        Colors.transparent,
        WsPalette.liftPressed,
      ),
      WsButtonVariant.onHero => (
        enabled ? WsPalette.card : WsPalette.sunken,
        enabled ? WsPalette.accent : WsPalette.muted,
        Colors.transparent,
        enabled && !_pressed ? WsPalette.lift1 : WsPalette.liftPressed,
      ),
    };

    final duration = ReduceMotion.duration(
      context,
      const Duration(milliseconds: 160),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        child: AnimatedScale(
          scale: _pressed && enabled ? 0.99 : 1.0,
          duration: duration,
          curve: Curves.easeOut,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(WsShape.pill),
              boxShadow: shadow,
            ),
            child: Material(
              color: bg,
              borderRadius: BorderRadius.circular(WsShape.pill),
              child: InkWell(
                onTap: enabled ? widget.onPressed : null,
                onHighlightChanged: (v) => setState(() => _pressed = v),
                borderRadius: BorderRadius.circular(WsShape.pill),
                focusColor: WsPalette.accentSoft,
                child: Container(
                  height: height,
                  width: widget.expand ? double.infinity : null,
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 18,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(WsShape.pill),
                    border: Border.all(
                      color: _focused ? WsPalette.focus : border,
                      width: _focused ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: widget.expand
                        ? MainAxisSize.max
                        : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.loading) ...[
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: fg,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (widget.icon != null) ...[
                        Icon(widget.icon, size: 18, color: fg),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.wsType.cardTitle.copyWith(color: fg),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 44 px minimum round icon button with tooltip and semantic label.
class WsIconButton extends StatefulWidget {
  const WsIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.tooltip,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  State<WsIconButton> createState() => _WsIconButtonState();
}

class _WsIconButtonState extends State<WsIconButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      label: widget.semanticLabel,
      child: Tooltip(
        message: widget.tooltip ?? widget.semanticLabel,
        excludeFromSemantics: true,
        child: FocusableActionDetector(
          onShowFocusHighlight: (focused) => setState(() => _focused = focused),
          child: Container(
            decoration: const BoxDecoration(
              color: WsPalette.card,
              shape: BoxShape.circle,
              boxShadow: WsPalette.lift1,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: widget.onPressed,
                customBorder: const CircleBorder(),
                focusColor: WsPalette.accentSoft,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _focused ? WsPalette.focus : WsPalette.border,
                      width: _focused ? 2 : 1,
                    ),
                  ),
                  child: Icon(
                    widget.icon,
                    size: 20,
                    color: widget.onPressed == null
                        ? WsPalette.muted
                        : WsPalette.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text field with 48 px height, 16 px radius, label, helper, and error text.
class WsField extends StatelessWidget {
  const WsField({
    required this.label,
    this.controller,
    this.focusNode,
    this.helperText,
    this.errorText,
    this.hintText,
    this.onChanged,
    this.obscureText = false,
    this.suffixIcon,
    super.key,
  });

  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? helperText;
  final String? errorText;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final bool obscureText;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.meta.copyWith(color: WsPalette.ink)),
        const SizedBox(height: 6),
        SizedBox(
          height: 48,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            obscureText: obscureText,
            style: type.body.copyWith(color: WsPalette.ink),
            decoration: InputDecoration(
              hintText: hintText,
              suffixIcon: suffixIcon,
              filled: true,
              fillColor: WsPalette.card,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(WsShape.field),
                borderSide: BorderSide(
                  color: errorText != null
                      ? WsPalette.danger
                      : WsPalette.border,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(WsShape.field),
                borderSide: BorderSide(
                  color: errorText != null ? WsPalette.danger : WsPalette.focus,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
        if (errorText != null && errorText!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(errorText!, style: type.meta.copyWith(color: WsPalette.danger)),
        ] else if (helperText != null && helperText!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(helperText!, style: type.meta.copyWith(color: WsPalette.muted)),
        ],
      ],
    );
  }
}

/// Option item for [WsSegmented].
class WsSegmentOption<T> {
  const WsSegmentOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// Inset segmented control: [WsPalette.track] track, 40 px height, white selected
/// thumb with `WsPalette.lift1`, 160 ms ease-out animation.
class WsSegmented<T> extends StatelessWidget {
  const WsSegmented({
    required this.options,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final List<WsSegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final duration = ReduceMotion.duration(
      context,
      const Duration(milliseconds: 160),
    );
    return Container(
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: WsPalette.track,
        borderRadius: BorderRadius.circular(WsShape.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            Semantics(
              button: true,
              selected: option.value == value,
              label: option.label,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () => onChanged(option.value),
                  borderRadius: BorderRadius.circular(WsShape.pill),
                  child: AnimatedContainer(
                    duration: duration,
                    curve: Curves.easeOut,
                    constraints: const BoxConstraints(
                      minHeight: 32,
                      minWidth: 44,
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 14,
                    ),
                    decoration: BoxDecoration(
                      color: option.value == value
                          ? WsPalette.card
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(WsShape.pill),
                      boxShadow: option.value == value ? WsPalette.lift1 : null,
                    ),
                    child: Text(
                      option.label,
                      style: type.meta.copyWith(
                        color: option.value == value
                            ? WsPalette.ink
                            : WsPalette.muted,
                        fontWeight: option.value == value
                            ? FontWeight.w600
                            : FontWeight.w500,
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

/// Inline status banner, optionally dismissible.
class WsBanner extends StatelessWidget {
  const WsBanner({
    required this.message,
    this.tone = WsTone.info,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    super.key,
  });

  final String message;
  final WsTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = wsToneColors(tone);
    final icon = switch (tone) {
      WsTone.neutral => Icons.info_outline,
      WsTone.info => Icons.info_outline,
      WsTone.success => Icons.check_circle_outline,
      WsTone.warning => Icons.warning_amber_rounded,
      WsTone.danger => Icons.error_outline,
    };

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 16,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(WsShape.control),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colors.fg),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: context.wsType.body.copyWith(color: WsPalette.ink),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 12),
            WsButton(
              label: actionLabel!,
              onPressed: onAction,
              variant: WsButtonVariant.ghost,
            ),
          ],
          if (onDismiss != null) ...[
            const SizedBox(width: 8),
            WsIconButton(
              icon: Icons.close,
              semanticLabel: MaterialLocalizations.of(context).closeButtonLabel,
              onPressed: onDismiss,
            ),
          ],
        ],
      ),
    );
  }
}

/// Loading placeholder skeleton with 12 px rounded bars.
class WsSkeleton extends StatelessWidget {
  const WsSkeleton({this.lines = 3, this.card = true, super.key});

  final int lines;
  final bool card;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < lines; i++) ...[
          FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: i == 0 ? 0.45 : (i.isEven ? 0.85 : 0.65),
            child: Container(
              height: i == 0 ? 20 : 14,
              decoration: BoxDecoration(
                color: WsPalette.track,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          if (i < lines - 1) const SizedBox(height: 12),
        ],
      ],
    );
    return card ? WsSurface(child: body) : body;
  }
}

/// Explicit empty state with optional action.
class WsEmpty extends StatelessWidget {
  const WsEmpty({
    required this.title,
    this.body,
    this.icon = Icons.inbox_outlined,
    this.action,
    super.key,
  });

  final String title;
  final String? body;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return WsSurface(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: WsPalette.sunken,
                borderRadius: BorderRadius.circular(WsShape.control),
              ),
              child: Icon(icon, size: 24, color: WsPalette.muted),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: type.section.copyWith(color: WsPalette.ink),
            ),
            if (body != null && body!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: type.body.copyWith(color: WsPalette.muted),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// Explicit error state with retry action.
class WsError extends StatelessWidget {
  const WsError({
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
    final type = context.wsType;
    return WsSurface(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: WsPalette.dangerSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.error_outline,
              size: 20,
              color: WsPalette.danger,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: type.body.copyWith(color: WsPalette.ink),
            ),
          ),
          const SizedBox(width: 12),
          WsButton(
            label: retryLabel,
            onPressed: onRetry,
            variant: WsButtonVariant.tonal,
          ),
        ],
      ),
    );
  }
}

/// Modal bottom sheet base: 28 px top radius, drag handle, title, scrollable
/// body, and optional pinned footer actions.
class WsSheet extends StatelessWidget {
  const WsSheet({
    required this.title,
    required this.body,
    this.actions,
    super.key,
  });

  final String title;
  final Widget body;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WsPalette.card,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(WsShape.sheet),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: WsPalette.track,
                  borderRadius: BorderRadius.circular(WsShape.pill),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 12),
              child: Text(
                title,
                style: context.wsType.section.copyWith(color: WsPalette.ink),
              ),
            ),
            Container(height: 1, color: WsPalette.border),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.all(24),
                child: body,
              ),
            ),
            if (actions != null) ...[
              Container(height: 1, color: WsPalette.border),
              Padding(
                padding: const EdgeInsetsDirectional.all(16),
                child: actions!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Column definition for [WsTable].
class WsTableColumn {
  const WsTableColumn({
    required this.label,
    this.flex = 1,
    this.numeric = false,
  });

  final String label;
  final int flex;
  final bool numeric;
}

/// Simple responsive table: header row + rows with hairline separators.
class WsTable extends StatelessWidget {
  const WsTable({
    required this.columns,
    required this.rows,
    this.onRowTap,
    super.key,
  });

  final List<WsTableColumn> columns;
  final List<List<Widget>> rows;
  final ValueChanged<int>? onRowTap;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          child: Row(
            children: [
              for (final col in columns)
                Expanded(
                  flex: col.flex,
                  child: Align(
                    alignment: col.numeric
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: Text(
                      col.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.meta.copyWith(color: WsPalette.muted),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(height: 1, color: WsPalette.border),
        for (var i = 0; i < rows.length; i++)
          DecoratedBox(
            decoration: BoxDecoration(
              border: i < rows.length - 1
                  ? const Border(bottom: BorderSide(color: WsPalette.border))
                  : null,
            ),
            child: InkWell(
              onTap: onRowTap == null ? null : () => onRowTap!(i),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: WsRow.desktop),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      for (var c = 0; c < columns.length; c++)
                        Expanded(
                          flex: columns[c].flex,
                          child: Align(
                            alignment: columns[c].numeric
                                ? AlignmentDirectional.centerEnd
                                : AlignmentDirectional.centerStart,
                            child: c < rows[i].length
                                ? rows[i][c]
                                : const SizedBox.shrink(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
