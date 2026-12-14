import 'package:flutter/material.dart';

import 'torque_palette.dart';
import 'torque_tokens.dart';

/// Label-above text field: 56 px control, 14 radius, 2 px signal focus ring,
/// inline validator errors from the surrounding Form.
class TorqueField extends StatelessWidget {
  const TorqueField({
    required this.label,
    this.controller,
    this.focusNode,
    this.hint,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.obscure = false,
    this.enabled = true,
    this.validator,
    this.onSubmitted,
    this.trailing,
    this.textDirection,
    this.prefixIcon,
    this.errorText,
    this.helperText,
    this.onChanged,
    this.minLines,
    this.maxLines,
    super.key,
  });

  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hint;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<String>? autofillHints;
  final bool obscure;
  final bool enabled;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;
  final TextDirection? textDirection;
  final IconData? prefixIcon;
  final String? errorText;
  final String? helperText;
  final ValueChanged<String>? onChanged;
  final int? minLines;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
      borderSide: const BorderSide(color: TorquePalette.border),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The caption is announced through the field's own semantics below,
        // so the visual text must not be announced a second time.
        ExcludeSemantics(
          child: Text(
            label,
            style: type.meta.copyWith(
              color: TorquePalette.ink2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: TorqueTokens.s8),
        // Caption first, then the field's hint/value/error, matching how the
        // screen reads top to bottom (S8 pre-check: hints preceded captions).
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            obscureText: obscure,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            validator: validator,
            onChanged: onChanged,
            minLines: minLines,
            // Obscured fields must stay single-line (TextFormField default).
            maxLines: maxLines ?? (obscure ? 1 : null),
            onFieldSubmitted: onSubmitted,
            textDirection: textDirection,
            style: type.body,
            decoration: InputDecoration(
              hintText: hint,
              errorText: errorText,
              helperText: helperText,
              helperStyle: type.meta.copyWith(color: TorquePalette.muted),
              hintStyle: type.body.copyWith(color: TorquePalette.ink3),
              prefixIcon: prefixIcon == null
                  ? null
                  : Icon(prefixIcon, size: 20, color: TorquePalette.ink2),
              suffixIcon: trailing,
              filled: true,
              fillColor: TorquePalette.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: TorqueTokens.s16,
                vertical: TorqueTokens.s16,
              ),
              constraints: const BoxConstraints(
                minHeight: TorqueTokens.controlHeight,
              ),
              border: outline,
              enabledBorder: outline,
              disabledBorder: outline.copyWith(
                borderSide: const BorderSide(color: TorquePalette.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
                borderSide: const BorderSide(
                  color: TorquePalette.focus,
                  width: 2,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
                borderSide: const BorderSide(color: TorquePalette.danger),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
                borderSide: const BorderSide(
                  color: TorquePalette.danger,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
