import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// What the technician chose in the unsaved-changes dialog (T-02).
enum ItemExitAction { stay, discard, save }

/// Exit protection for the item sheet (T-02): leaving with unsaved edits
/// asks first - discard, stay, or save and finish. Copy reuses the frozen
/// l10n keys (no new keys): title = Close, actions = Cancel / Discard /
/// Save & finish.
Future<void> handleItemSheetExit({
  required BuildContext context,
  required bool Function() isDirty,
  required bool Function() canSave,
  required Future<void> Function() save,
  required VoidCallback close,
}) async {
  if (!isDirty()) {
    close();
    return;
  }
  final action = await showItemExitDialog(context, canSave: canSave());
  if (!context.mounted || action == null || action == ItemExitAction.stay) {
    return;
  }
  if (action == ItemExitAction.discard) {
    close();
    return;
  }
  if (isDirty()) {
    await save();
  }
  if (context.mounted && !isDirty()) {
    close();
  }
}

/// The confirmation itself; null = dismissed (treated as stay).
Future<ItemExitAction?> showItemExitDialog(
  BuildContext context, {
  required bool canSave,
}) {
  final t = UiStrings.of(context);
  return showTorqueModal<ItemExitAction>(
    context: context,
    builder: (modalContext) {
      final type = modalContext.torque.type;
      return Padding(
        padding: const EdgeInsets.all(TorqueTokens.s20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t(TechnicianKeys.technicianItemClose), style: type.section),
            const SizedBox(height: TorqueTokens.s20),
            TorqueButton(
              key: const Key('item-exit-save'),
              label: t(TechnicianKeys.technicianSaveAndFinish),
              onPressed: canSave
                  ? () => Navigator.of(modalContext).pop(ItemExitAction.save)
                  : null,
            ),
            const SizedBox(height: TorqueTokens.s12),
            Row(
              children: [
                Expanded(
                  child: TorqueButton(
                    key: const Key('item-exit-discard'),
                    label: t(CommonKeys.buttonDiscard),
                    variant: TorqueButtonVariant.danger,
                    expand: true,
                    onPressed: () =>
                        Navigator.of(modalContext).pop(ItemExitAction.discard),
                  ),
                ),
                const SizedBox(width: TorqueTokens.s12),
                Expanded(
                  child: TorqueButton(
                    key: const Key('item-exit-stay'),
                    label: t(CommonKeys.buttonCancel),
                    variant: TorqueButtonVariant.ghost,
                    expand: true,
                    onPressed: () =>
                        Navigator.of(modalContext).pop(ItemExitAction.stay),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
