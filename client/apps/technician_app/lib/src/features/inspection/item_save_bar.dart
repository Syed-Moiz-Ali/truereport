import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Sticky item-sheet footer (T4): Skip (ghost) + primary "Save & next"
/// ("Save" on the last item) at 56px. When the form cannot save, the
/// primary is disabled and the first validation reason shows as a
/// muted line above it. Read-only shows a single tonal Close (legacy
/// behaviour; there is no save primary).
class ItemSaveBar extends StatelessWidget {
  const ItemSaveBar({
    required this.primaryLabel,
    required this.onPrimary,
    this.saving = false,
    this.skipLabel,
    this.onSkip,
    this.readOnly = false,
    this.validationLine,
    this.canSave = true,
    super.key,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool saving;
  final String? skipLabel;
  final VoidCallback? onSkip;
  final bool readOnly;

  /// Muted reason line shown above the buttons when [canSave] is false.
  final String? validationLine;
  final bool canSave;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final showSkip = !readOnly && skipLabel != null && onSkip != null;
    final primary = TorqueButton(
      key: const Key('item-sheet-primary'),
      label: primaryLabel,
      variant: readOnly
          ? TorqueButtonVariant.tonal
          : TorqueButtonVariant.primary,
      loading: saving,
      expand: !showSkip,
      onPressed: saving || (!readOnly && !canSave) ? null : onPrimary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!readOnly && !canSave && validationLine != null) ...[
          Text(
            validationLine!,
            key: const Key('item-sheet-validation-line'),
            style: type.meta.copyWith(color: TorquePalette.muted),
            maxLines: 2,
          ),
          const SizedBox(height: TorqueTokens.s8),
        ],
        if (!showSkip)
          primary
        else
          Row(
            children: [
              TorqueButton(
                key: const Key('item-sheet-skip'),
                label: skipLabel!,
                variant: TorqueButtonVariant.ghost,
                onPressed: saving ? null : onSkip,
              ),
              const SizedBox(width: TorqueTokens.s12),
              Expanded(child: primary),
            ],
          ),
      ],
    );
  }
}
