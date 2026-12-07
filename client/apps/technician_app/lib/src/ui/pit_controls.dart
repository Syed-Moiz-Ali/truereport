import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:technician_app/src/ui/pit_theme.dart';
import 'package:technician_app/src/ui/pit_tokens.dart';

enum PitButtonVariant { primary, tonal, ghost, danger, dangerText, text }

class PitPress extends StatefulWidget {
  const PitPress({
    required this.child,
    this.onTap,
    this.semanticLabel,
    this.selected = false,
    this.radius = PitTokens.radiusControl,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool selected;
  final double radius;

  @override
  State<PitPress> createState() => _PitPressState();
}

class _PitPressState extends State<PitPress> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  bool get _enabled => widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final duration = pit.motion.fast(context);
    final scale = (_pressed && _enabled && !MediaQuery.disableAnimationsOf(context))
        ? pit.motion.pressScale
        : 1.0;

    return Semantics(
      button: true,
      enabled: _enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: _enabled,
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        shortcuts: const <ShortcutActivator, Intent>{},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
          child: AnimatedScale(
            scale: scale,
            duration: duration,
            curve: pit.motion.enter,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.radius),
                color: _hovered && _enabled ? pit.colors.accentSubtle : null,
                border: _focused
                    ? Border.all(
                        color: pit.colors.focus,
                        width: PitTokens.focusRingWidth,
                      )
                    : null,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class PitButton extends StatelessWidget {
  const PitButton({
    required this.label,
    required this.onPressed,
    this.variant = PitButtonVariant.primary,
    this.loading = false,
    this.icon,
    this.expand = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final PitButtonVariant variant;
  final bool loading;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final enabled = onPressed != null && !loading;
    final height = variant == PitButtonVariant.primary
        ? pit.sizes.primary
        : pit.sizes.secondary;

    final (Color bg, Color fg, Color? border) = switch (variant) {
      PitButtonVariant.primary => (
          enabled ? pit.colors.accent : pit.colors.surfaceSunken,
          enabled ? pit.colors.onAccent : pit.colors.ink3,
          null,
        ),
      PitButtonVariant.tonal => (
          pit.colors.accentSubtle,
          enabled ? pit.colors.accent : pit.colors.ink3,
          null,
        ),
      PitButtonVariant.ghost => (
          pit.colors.surface,
          enabled ? pit.colors.ink : pit.colors.ink3,
          pit.colors.borderStrong,
        ),
      PitButtonVariant.danger => (
          pit.tones.pair(PitTone.danger).$2,
          pit.tones.pair(PitTone.danger).$1,
          pit.tones.pair(PitTone.danger).$1,
        ),
      PitButtonVariant.dangerText => (
          pit.colors.canvas.withValues(alpha: 0),
          enabled ? pit.tones.pair(PitTone.danger).$1 : pit.colors.ink3,
          null,
        ),
      PitButtonVariant.text => (
          pit.colors.canvas.withValues(alpha: 0),
          enabled ? pit.colors.accent : pit.colors.ink3,
          null,
        ),
    };

    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    final content = Container(
      constraints: BoxConstraints(minHeight: height),
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: pit.space.s20,
        vertical: pit.space.s8,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(pit.radius.control),
        border: border != null ? Border.all(color: border) : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: loading ? 0 : 1,
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: pit.space.s20, color: fg),
                  SizedBox(width: pit.space.s8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: highScale ? 2 : 1,
                    overflow: highScale ? null : TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: pit.type.button.copyWith(color: fg),
                  ),
                ),
              ],
            ),
          ),
          if (loading)
            SizedBox(
              width: pit.space.s16,
              height: pit.space.s16,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: fg,
                    width: PitTokens.focusRingWidth,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final wrapped = PitPress(
      onTap: enabled ? onPressed : null,
      semanticLabel: label,
      radius: pit.radius.control,
      child: content,
    );

    return expand ? SizedBox(width: double.infinity, child: wrapped) : wrapped;
  }
}

class PitIconButton extends StatelessWidget {
  const PitIconButton({
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.selected = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Tooltip(
      message: tooltip,
      child: PitPress(
        onTap: onPressed,
        semanticLabel: tooltip,
        selected: selected,
        radius: pit.radius.control,
        child: Container(
          width: pit.sizes.iconTarget,
          height: pit.sizes.iconTarget,
          decoration: BoxDecoration(
            color: selected ? pit.colors.accentSubtle : pit.colors.surface,
            borderRadius: BorderRadius.circular(pit.radius.control),
            border: Border.all(
              color: selected ? pit.colors.accent : pit.colors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: pit.space.s20,
            color: selected ? pit.colors.accent : pit.colors.ink,
          ),
        ),
      ),
    );
  }
}

class PitField extends StatefulWidget {
  const PitField({
    required this.label,
    required this.controller,
    this.hint,
    this.helper,
    this.error,
    this.obscure = false,
    this.keyboardType,
    this.maxLength,
    this.trailing,
    this.focusNode,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.inputFormatters,
    this.textDirection,
    this.enabled = true,
    this.validator,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? helper;
  final String? error;
  final bool obscure;
  final TextInputType? keyboardType;
  final int? maxLength;
  final Widget? trailing;
  final FocusNode? focusNode;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final TextDirection? textDirection;
  final bool enabled;
  final FormFieldValidator<String>? validator;

  @override
  State<PitField> createState() => _PitFieldState();
}

class _PitFieldState extends State<PitField> {
  FocusNode? _internalFocus;
  bool _focused = false;

  FocusNode get _effectiveFocus =>
      widget.focusNode ?? (_internalFocus ??= FocusNode());

  void _onFocusChanged() {
    if (mounted) setState(() => _focused = _effectiveFocus.hasFocus);
  }

  @override
  void initState() {
    super.initState();
    _effectiveFocus.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant PitField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChanged);
      _internalFocus?.removeListener(_onFocusChanged);
      _effectiveFocus.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onFocusChanged);
    _internalFocus?.removeListener(_onFocusChanged);
    _internalFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final (dangerFg, _) = pit.tones.pair(PitTone.danger);

    return FormField<String>(
      validator: widget.validator == null
          ? null
          : (_) => widget.validator!(widget.controller.text),
      builder: (field) {
        final effectiveError =
            (widget.error != null && widget.error!.isNotEmpty)
                ? widget.error
                : field.errorText;
        final hasError = effectiveError != null && effectiveError.isNotEmpty;
        final borderColor = hasError
            ? dangerFg
            : (_focused ? pit.colors.focus : pit.colors.borderStrong);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.label,
              style: pit.type.bodySm.copyWith(color: pit.colors.ink),
            ),
            SizedBox(height: pit.space.s8),
            Container(
              constraints: BoxConstraints(minHeight: pit.sizes.field),
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: pit.space.s16,
              ),
              decoration: BoxDecoration(
                color: widget.enabled
                    ? pit.colors.surface
                    : pit.colors.surfaceMuted,
                borderRadius: BorderRadius.circular(pit.radius.control),
                border: Border.all(
                  color: borderColor,
                  width: _focused || hasError ? PitTokens.focusRingWidth : 1,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      focusNode: _effectiveFocus,
                      controller: widget.controller,
                      obscureText: widget.obscure,
                      keyboardType: widget.keyboardType,
                      maxLength: widget.maxLength,
                      autofillHints: widget.autofillHints,
                      textInputAction: widget.textInputAction,
                      onSubmitted: widget.onSubmitted,
                      inputFormatters: widget.inputFormatters,
                      textDirection: widget.textDirection,
                      enabled: widget.enabled,
                      onChanged: (v) {
                        if (field.hasError) {
                          field.didChange(v);
                        }
                      },
                      style: pit.type.body,
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        counterText: '',
                        hintText: widget.hint,
                        hintStyle: pit.type.body.copyWith(
                          color: pit.colors.ink3,
                        ),
                      ),
                    ),
                  ),
                  ?widget.trailing,
                ],
              ),
            ),
            if (hasError) ...[
              SizedBox(height: pit.space.s4),
              Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    size: pit.space.s16,
                    color: dangerFg,
                  ),
                  SizedBox(width: pit.space.s4),
                  Expanded(
                    child: Text(
                      effectiveError,
                      style: pit.type.meta.copyWith(color: dangerFg),
                    ),
                  ),
                ],
              ),
            ] else if (widget.helper != null && widget.helper!.isNotEmpty) ...[
              SizedBox(height: pit.space.s4),
              Text(widget.helper!, style: pit.type.meta),
            ],
          ],
        );
      },
    );
  }
}

class PitSheet extends StatelessWidget {
  const PitSheet({
    required this.title,
    required this.child,
    this.action,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return FocusScope(
      autofocus: true,
      child: Container(
        decoration: BoxDecoration(
          color: pit.colors.surface,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(pit.radius.sheet),
          ),
          border: Border.all(color: pit.colors.border),
        ),
        padding: EdgeInsetsDirectional.fromSTEB(
          pit.space.s20,
          pit.space.s12,
          pit.space.s20,
          pit.space.s24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: PitTokens.sheetGrabberWidth,
                height: PitTokens.sheetGrabberHeight,
                decoration: BoxDecoration(
                  color: pit.colors.borderStrong,
                  borderRadius: BorderRadius.circular(pit.radius.pill),
                ),
              ),
            ),
            SizedBox(height: pit.space.s16),
            Row(
              children: [
                Expanded(child: Text(title, style: pit.type.section)),
                ?action,
              ],
            ),
            SizedBox(height: pit.space.s16),
            child,
          ],
        ),
      ),
    );
  }
}
