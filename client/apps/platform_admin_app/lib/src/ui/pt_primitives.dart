import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/src/ui/pt_palette.dart';
import 'package:platform_admin_app/src/ui/pt_tokens.dart';

/// Semantic tone shared across pills, banners, and status indicators.
enum PtTone { neutral, info, success, warning, danger }

/// Surface variant for [PtSurface].
enum PtSurfaceTone { card, hero, sunken, table }

/// Button variants for [PtButton].
enum PtButtonVariant { primary, tonal, ghost, danger, onHero }

/// Resolves [PtTone] into foreground and soft background colors from [PtPalette].
({Color fg, Color bg}) ptToneColors(PtTone tone) {
  return switch (tone) {
    PtTone.neutral => (fg: PtPalette.muted, bg: PtPalette.sunken),
    PtTone.info => (fg: PtPalette.info, bg: PtPalette.infoSoft),
    PtTone.success => (fg: PtPalette.success, bg: PtPalette.successSoft),
    PtTone.warning => (fg: PtPalette.warning, bg: PtPalette.warningSoft),
    PtTone.danger => (fg: PtPalette.danger, bg: PtPalette.dangerSoft),
  };
}

/// Parses a reference-data tone string (`neutral`, `info`, `success`, `warning`,
/// `danger`) into [PtTone].
PtTone ptToneFromString(String? raw) {
  return switch ((raw ?? '').trim().toLowerCase()) {
    'info' => PtTone.info,
    'success' => PtTone.success,
    'warning' => PtTone.warning,
    'danger' || 'error' => PtTone.danger,
    _ => PtTone.neutral,
  };
}

/// Primary Control Room surface: 20 px radius, 1 px border, and [PtPalette.lift1].
class PtSurface extends StatelessWidget {
  const PtSurface({
    required this.child,
    this.tone = PtSurfaceTone.card,
    this.header,
    this.trailing,
    this.padding,
    super.key,
  });

  final Widget child;
  final PtSurfaceTone tone;
  final Widget? header;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final defaultPad = tone == PtSurfaceTone.table
        ? EdgeInsets.zero
        : EdgeInsetsDirectional.all(context.isPhone ? 16 : 20);
    final pad = padding ?? defaultPad;

    final decoration = switch (tone) {
      PtSurfaceTone.card => BoxDecoration(
        color: PtPalette.card,
        border: Border.all(color: PtPalette.border),
        borderRadius: BorderRadius.circular(PtShape.card),
        boxShadow: PtPalette.lift1,
      ),
      PtSurfaceTone.hero => BoxDecoration(
        gradient: PtPalette.heroGradient,
        borderRadius: BorderRadius.circular(PtShape.card),
        boxShadow: PtPalette.lift2,
      ),
      PtSurfaceTone.sunken => BoxDecoration(
        color: PtPalette.sunken,
        border: Border.all(color: PtPalette.border),
        borderRadius: BorderRadius.circular(PtShape.card),
      ),
      PtSurfaceTone.table => BoxDecoration(
        color: PtPalette.card,
        border: Border.all(color: PtPalette.border),
        borderRadius: BorderRadius.circular(PtShape.card),
        boxShadow: PtPalette.lift1,
      ),
    };

    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (header != null || trailing != null) ...[
          Padding(
            padding: tone == PtSurfaceTone.table
                ? const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 12)
                : EdgeInsets.zero,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (header != null) Expanded(child: header!),
                if (trailing != null) ...[const SizedBox(width: 12), trailing!],
              ],
            ),
          ),
          if (tone != PtSurfaceTone.table) const SizedBox(height: 16),
        ],
        child,
      ],
    );

    return Container(
      decoration: decoration,
      clipBehavior: tone == PtSurfaceTone.table ? Clip.antiAlias : Clip.none,
      padding: pad,
      child: inner,
    );
  }
}

/// Section header inside or above a [PtSurface].
class PtSectionHeader extends StatelessWidget {
  const PtSectionHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: type.section),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: type.meta),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// List row tile: 52 desktop / 64 phone min height, 36 leading tile, inset divider.
class PtRowTile extends StatelessWidget {
  const PtRowTile({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.showDivider = false,
    super.key,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final minHeight = PtRow.heightFor(width);
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              SizedBox(width: 36, height: 36, child: Center(child: leading)),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  title,
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    subtitle!,
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onTap != null)
          InkWell(
            onTap: onTap,
            focusColor: PtPalette.accentSoft,
            hoverColor: PtPalette.sunken,
            child: row,
          )
        else
          row,
        if (showDivider)
          const Divider(
            height: 1,
            thickness: 1,
            indent: 16,
            endIndent: 16,
            color: PtPalette.border,
          ),
      ],
    );
  }
}

/// Clean table primitive with a header row and hairline-separated data rows.
class PtTable extends StatelessWidget {
  const PtTable({
    required this.columns,
    required this.rows,
    this.columnFlex,
    super.key,
  });

  final List<Widget> columns;
  final List<List<Widget>> rows;
  final List<int>? columnFlex;

  @override
  Widget build(BuildContext context) {
    final flexes = columnFlex ?? List<int>.filled(columns.length, 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          color: PtPalette.sunken,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 10,
          ),
          child: Row(
            children: [
              for (var i = 0; i < columns.length; i++)
                Expanded(flex: flexes[i], child: columns[i]),
            ],
          ),
        ),
        for (var r = 0; r < rows.length; r++) ...[
          const Divider(height: 1, thickness: 1, color: PtPalette.border),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: PtRow.desktop),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              child: Row(
                children: [
                  for (var i = 0; i < rows[r].length; i++)
                    Expanded(flex: flexes[i], child: rows[r][i]),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Filled tonal pill (30 px height) with a leading dot.
class PtPill extends StatelessWidget {
  const PtPill({
    required this.label,
    this.tone = PtTone.neutral,
    this.showDot = true,
    super.key,
  });

  final String label;
  final PtTone tone;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final colors = ptToneColors(tone);
    final type = context.ptType;
    return Container(
      height: 30,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(PtShape.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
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
            style: type.micro.copyWith(
              color: colors.fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Action button: 48 desktop / 52 phone height, pill radius, 5 variants.
class PtButton extends StatelessWidget {
  const PtButton({
    required this.label,
    required this.onPressed,
    this.variant = PtButtonVariant.primary,
    this.icon,
    this.busy = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final PtButtonVariant variant;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final height = context.isPhone ? 52.0 : 48.0;
    final type = context.ptType;

    final ({Color bg, Color fg, Color border}) colors = switch (variant) {
      PtButtonVariant.primary => (
        bg: PtPalette.accent,
        fg: PtPalette.onAccent,
        border: PtPalette.accent,
      ),
      PtButtonVariant.tonal => (
        bg: PtPalette.accentSoft,
        fg: PtPalette.accent,
        border: PtPalette.accentSoft,
      ),
      PtButtonVariant.ghost => (
        bg: Colors.transparent,
        fg: PtPalette.ink,
        border: PtPalette.border,
      ),
      PtButtonVariant.danger => (
        bg: PtPalette.dangerSoft,
        fg: PtPalette.danger,
        border: PtPalette.dangerSoft,
      ),
      PtButtonVariant.onHero => (
        bg: PtPalette.onAccent,
        fg: PtPalette.accent,
        border: PtPalette.onAccent,
      ),
    };

    final effectiveOnPressed = busy ? null : onPressed;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (busy) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(colors.fg),
            ),
          ),
          const SizedBox(width: 8),
        ] else if (icon != null) ...[
          Icon(icon, size: 18, color: colors.fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.body.copyWith(
              color: colors.fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height, minWidth: 44),
      child: Material(
        color: effectiveOnPressed == null
            ? colors.bg.withValues(alpha: 0.6)
            : colors.bg,
        shape: StadiumBorder(
          side: variant == PtButtonVariant.ghost
              ? BorderSide(color: colors.border)
              : BorderSide.none,
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: effectiveOnPressed,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 18,
              vertical: 12,
            ),
            child: Center(widthFactor: 1, child: child),
          ),
        ),
      ),
    );
  }
}

/// 44x44 minimum icon-only button with semantic label and focus ring.
class PtIconButton extends StatelessWidget {
  const PtIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.color = PtPalette.ink,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Material IconButton (not a bare InkResponse): InkResponse measured at
    // unbounded constraints — e.g. a min-size Column header row inside a
    // dialog route — sizes itself to the 100000px unbounded extent instead
    // of its child. IconButton constrains itself at any incoming size.
    //
    // The tooltip stays for pointer users, but its semantics and the button's
    // are excluded: one outer node carries label + button role + tap action.
    return Semantics(
      label: semanticLabel,
      button: true,
      enabled: onPressed != null,
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: semanticLabel,
        child: IconButton(
          icon: Icon(icon, size: 20, color: color),
          onPressed: onPressed,
          style: IconButton.styleFrom(
            fixedSize: const Size(44, 44),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: color,
            focusColor: PtPalette.accentSoft,
            hoverColor: PtPalette.sunken,
            highlightColor: Colors.transparent,
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
          ),
        ),
      ),
    );
  }
}

/// Text field: 48 px height, 14 px radius, label, helper, and error text.
class PtField extends StatelessWidget {
  const PtField({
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
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.meta.copyWith(color: PtPalette.ink)),
        const SizedBox(height: 6),
        SizedBox(
          height: 48,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            obscureText: obscureText,
            style: type.body,
            decoration: InputDecoration(
              hintText: hintText,
              suffixIcon: suffixIcon,
              filled: true,
              fillColor: PtPalette.card,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PtShape.field),
                borderSide: BorderSide(
                  color: errorText != null
                      ? PtPalette.danger
                      : PtPalette.border,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PtShape.field),
                borderSide: BorderSide(
                  color: errorText != null ? PtPalette.danger : PtPalette.focus,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 4),
          Text(errorText!, style: type.micro.copyWith(color: PtPalette.danger)),
        ] else if (helperText != null) ...[
          const SizedBox(height: 4),
          Text(helperText!, style: type.micro),
        ],
      ],
    );
  }
}

/// Dropdown mirroring [PtField]'s frame (label above, 48px field).
/// [value] must be present in [items] whenever [items] is non-empty.
class PtDropdown extends StatelessWidget {
  const PtDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    super.key,
  });

  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.meta.copyWith(color: PtPalette.ink)),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          // Min height keeps the 48 px control at 1x while letting the field
          // grow instead of clipping at large text scales.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: DropdownButtonFormField<String>(
              initialValue: value,
              isExpanded: true,
              icon: const Icon(
                Icons.expand_more_rounded,
                color: PtPalette.muted,
              ),
              style: type.body,
              decoration: InputDecoration(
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
                  borderSide: const BorderSide(
                    color: PtPalette.focus,
                    width: 2,
                  ),
                ),
              ),
              items: items
                  .map(
                    (item) => DropdownMenuItem<String>(
                      value: item,
                      child: Text(item, style: type.body),
                    ),
                  )
                  .toList(growable: false),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

/// Segmented control with track + animated thumb (160 ms).
class PtSegmented<T> extends StatelessWidget {
  const PtSegmented({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
    this.scrollable = false,
    super.key,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    Widget segment(T v) => GestureDetector(
      onTap: () => onChanged(v),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 12,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: v == selected ? PtPalette.card : Colors.transparent,
          borderRadius: BorderRadius.circular(PtShape.pill),
          boxShadow: v == selected ? PtPalette.lift1 : null,
        ),
        child: Center(
          child: Text(
            labelOf(v),
            maxLines: 1,
            overflow: scrollable ? null : TextOverflow.ellipsis,
            softWrap: !scrollable,
            style: type.meta.copyWith(
              color: v == selected ? PtPalette.ink : PtPalette.muted,
              fontWeight: v == selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final v in values)
          if (scrollable) segment(v) else Expanded(child: segment(v)),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: PtPalette.track,
        borderRadius: BorderRadius.circular(PtShape.pill),
      ),
      child: scrollable
          ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: row)
          : row,
    );
  }
}

/// Tone-based status banner with optional action.
class PtBanner extends StatelessWidget {
  const PtBanner({
    required this.message,
    this.tone = PtTone.info,
    this.title,
    this.action,
    super.key,
  });

  final String message;
  final PtTone tone;
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = ptToneColors(tone);
    final type = context.ptType;
    final icon = switch (tone) {
      PtTone.neutral => Icons.info_outline_rounded,
      PtTone.info => Icons.info_outline_rounded,
      PtTone.success => Icons.check_circle_outline_rounded,
      PtTone.warning => Icons.warning_amber_rounded,
      PtTone.danger => Icons.error_outline_rounded,
    };

    return Container(
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(PtShape.control),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackAction = action != null && constraints.maxWidth < 360;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: colors.fg),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (title != null && title!.isNotEmpty) ...[
                      Text(
                        title!,
                        style: type.body.copyWith(
                          color: colors.fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(message, style: type.body.copyWith(color: colors.fg)),
                    if (stackAction) ...[const SizedBox(height: 10), ?action],
                  ],
                ),
              ),
              if (!stackAction && action != null) ...[
                const SizedBox(width: 12),
                ?action,
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Neutral track skeleton placeholder.
class PtSkeleton extends StatelessWidget {
  const PtSkeleton({
    this.width,
    this.height = 16,
    this.radius = PtShape.control,
    super.key,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: PtPalette.track,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Empty state card with icon, title, message, and optional action.
class PtEmpty extends StatelessWidget {
  const PtEmpty({
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
    super.key,
  });

  final String title;
  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSurface(
      child: Center(
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 32, color: PtPalette.muted),
              const SizedBox(height: 12),
              Text(title, style: type.cardTitle, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(message, style: type.meta, textAlign: TextAlign.center),
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Error state card with retry button.
class PtError extends StatelessWidget {
  const PtError({
    required this.message,
    this.retryLabel,
    this.onRetry,
    super.key,
  });

  final String message;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return PtBanner(
      tone: PtTone.danger,
      message: message,
      action: onRetry != null && retryLabel != null
          ? PtButton(
              label: retryLabel!,
              variant: PtButtonVariant.danger,
              onPressed: onRetry,
            )
          : null,
    );
  }
}

/// Modal width breakpoint: at or above this width modals render as centred
/// dialogs, below it as bottom sheets (the one modal rule, W8b.1).
const double ptModalDialogBreakpoint = 768;

/// Shows a modal with the kit's single presentation rule: a centred
/// [PtDialog] at `>= 768` px, a bottom sheet below it. Drop-in replacement
/// for `showModalBottomSheet` at PtSheet call sites — the builder still
/// returns a [PtSheet], which selects its own chrome from the width.
Future<T?> showPtModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = true,
  Color? backgroundColor,
  Color? barrierColor,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  if (MediaQuery.sizeOf(context).width >= ptModalDialogBreakpoint) {
    return showDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      barrierColor: barrierColor,
      builder: (dialogContext) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.85,
          ),
          child: builder(dialogContext),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    builder: builder,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    backgroundColor: backgroundColor ?? Colors.transparent,
    barrierColor: barrierColor,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
  );
}

/// Centred dialog chrome for modals at `>= 768` px: white card, 20 px radius,
/// header row (title + close), scrollable body. No drag handle.
class PtDialog extends StatelessWidget {
  const PtDialog({
    required this.title,
    required this.child,
    this.trailing,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final closeLabel = UiStrings.of(context)(CommonKeys.buttonClose);
    // Avoid nesting Flexible inside Flexible (competing ParentDataWidgets):
    // a Flexible/Expanded child becomes this Column's flex child directly.
    final bodyChild = child is Flexible ? child : Flexible(child: child);
    return Semantics(
      container: true,
      label: title,
      // Material (not a bare Container) so TextField/dropdown descendants
      // have the Material ancestor they require inside a dialog route.
      child: Material(
        color: PtPalette.card,
        elevation: 8,
        shadowColor: PtPalette.ink.withValues(alpha: 0.14),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PtShape.card),
          side: const BorderSide(color: PtPalette.border),
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            24,
            20,
            24,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: type.section)),
                  if (trailing != null) ...[
                    const SizedBox(width: 12),
                    trailing!,
                  ] else
                    PtIconButton(
                      icon: Icons.close_rounded,
                      semanticLabel: closeLabel,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              bodyChild,
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal surface: bottom sheet below 768 px (drag handle, 24 px top radius),
/// centred [PtDialog] chrome at or above it. Prefer [showPtModal] at call
/// sites so the route itself also matches the width.
class PtSheet extends StatelessWidget {
  const PtSheet({
    required this.title,
    required this.child,
    this.trailing,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= ptModalDialogBreakpoint) {
      return PtDialog(title: title, trailing: trailing, child: child);
    }
    final type = context.ptType;
    return Container(
      decoration: const BoxDecoration(
        color: PtPalette.card,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PtShape.sheet),
        ),
      ),
      padding: EdgeInsetsDirectional.fromSTEB(
        24,
        16,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: PtPalette.border,
                  borderRadius: BorderRadius.circular(PtShape.pill),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text(title, style: type.section)),
                ?trailing,
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

/// Polite live region for a changing counter.
///
/// Wraps the widget that renders the number so assistive technology hears
/// exactly one announcement (`<label>: <value>`) when it changes. The visible
/// child is excluded from semantics so the label and the value are not
/// announced a second time.
class PtLiveCounter extends StatelessWidget {
  const PtLiveCounter({
    required this.label,
    required this.value,
    required this.child,
    super.key,
  });

  /// Localized counter label (never hardcoded English).
  final String label;

  /// The same value the child renders; an empty value means the label
  /// already carries the full message.
  final String value;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      label: value.isEmpty ? label : '$label: $value',
      excludeSemantics: true,
      child: child,
    );
  }
}

/// Compact KPI stat tile with tabular number/hero readout.
class PtStat extends StatelessWidget {
  const PtStat({
    required this.label,
    required this.value,
    this.meta,
    super.key,
  });

  final String label;
  final String value;
  final String? meta;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: type.meta),
          const SizedBox(height: 6),
          Text(value, style: type.hero),
          if (meta != null && meta!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(meta!, style: type.micro),
          ],
        ],
      ),
    );
  }
}

/// Horizontal underline tab bar: equal-width tabs at `>= 600` and horizontally
/// scrollable with soft edge fade and auto-scroll-into-view at `< 600`.
class PtTabBar<T> extends StatefulWidget {
  const PtTabBar({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
    super.key,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;

  @override
  State<PtTabBar<T>> createState() => _PtTabBarState<T>();
}

class _PtTabBarState<T> extends State<PtTabBar<T>> {
  final ScrollController _scrollController = ScrollController();
  late List<GlobalKey> _tabKeys;

  @override
  void initState() {
    super.initState();
    _tabKeys = List<GlobalKey>.generate(
      widget.values.length,
      (_) => GlobalKey(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollSelected());
  }

  @override
  void didUpdateWidget(covariant PtTabBar<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.values.length != widget.values.length) {
      _tabKeys = List<GlobalKey>.generate(
        widget.values.length,
        (_) => GlobalKey(),
      );
    }
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollSelected());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollSelected() {
    if (!mounted) return;
    final idx = widget.values.indexOf(widget.selected);
    if (idx < 0 || idx >= _tabKeys.length) return;
    final ctx = _tabKeys[idx].currentContext;
    if (ctx != null) {
      final ro = ctx.findRenderObject();
      if (ro is! RenderBox || !ro.hasSize) return;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        alignment: 0.5,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final isPhone = MediaQuery.sizeOf(context).width < PtBreakpoints.phone;
    final labelStyle = type.meta.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
    );

    Widget buildTab(int i, {required bool equalWidth}) {
      final value = widget.values[i];
      final active = value == widget.selected;
      final tab = InkWell(
        key: _tabKeys[i],
        onTap: () => widget.onChanged(value),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: PtPalette.border)),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                widget.labelOf(value),
                maxLines: 1,
                softWrap: false,
                style: labelStyle.copyWith(
                  color: active ? PtPalette.ink : PtPalette.muted,
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  height: 2,
                  color: active ? PtPalette.accent : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      );
      return equalWidth ? Expanded(child: tab) : tab;
    }

    if (!isPhone) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var i = 0; i < widget.values.length; i++)
            buildTab(i, equalWidth: true),
        ],
      );
    }

    return ShaderMask(
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          Colors.transparent,
          Colors.white,
          Colors.white,
          Colors.transparent,
        ],
        stops: <double>[0.0, 0.03, 0.94, 1.0],
      ).createShader(bounds),
      blendMode: BlendMode.dstIn,
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < widget.values.length; i++)
              buildTab(i, equalWidth: false),
          ],
        ),
      ),
    );
  }
}

/// Floating primary pill (`56` h, [PtPalette.lift2]) used by [PtShell] on
/// `< 1024` viewports.
class PtFloatingAction extends StatelessWidget {
  const PtFloatingAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PtShape.pill),
          boxShadow: PtPalette.lift2,
        ),
        child: SizedBox(
          height: 56,
          child: PtButton(
            label: label,
            icon: icon,
            onPressed: onPressed,
            busy: loading,
            variant: PtButtonVariant.primary,
          ),
        ),
      ),
    );
  }
}

/// One action inside [PtMenuButton].
class PtMenuItem<T> {
  const PtMenuItem({
    required this.value,
    required this.label,
    this.itemKey,
    this.icon,
    this.danger = false,
  });

  final T value;
  final String label;
  final Key? itemKey;
  final IconData? icon;
  final bool danger;
}

/// Styled overflow menu anchored to a `⋯` trigger (`44x44`, surface white,
/// radius `12`, soft shadow, `44` px items, no black focus outline).
class PtMenuButton<T> extends StatelessWidget {
  const PtMenuButton({
    required this.items,
    required this.onSelected,
    this.tooltip,
    super.key,
  });

  final List<PtMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Theme(
      data: Theme.of(context).copyWith(
        focusColor: Colors.transparent,
        hoverColor: PtPalette.sunken,
        splashColor: PtPalette.sunken,
        highlightColor: Colors.transparent,
      ),
      child: PopupMenuButton<T>(
        tooltip: tooltip ?? '',
        onSelected: onSelected,
        color: PtPalette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: PtPalette.ink.withValues(alpha: 0.14),
        padding: EdgeInsets.zero,
        menuPadding: const EdgeInsets.symmetric(vertical: 4),
        constraints: const BoxConstraints(minWidth: 180),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: PtPalette.border),
        ),
        itemBuilder: (menuContext) => [
          for (final item in items)
            PopupMenuItem<T>(
              key: item.itemKey,
              value: item.value,
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item.icon != null) ...[
                    Icon(
                      item.icon,
                      size: 18,
                      color: item.danger ? PtPalette.danger : PtPalette.muted,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    item.label,
                    style: type.body.copyWith(
                      color: item.danger ? PtPalette.danger : PtPalette.ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Icon(
              Icons.more_horiz_rounded,
              size: 20,
              color: PtPalette.muted,
            ),
          ),
        ),
      ),
    );
  }
}
