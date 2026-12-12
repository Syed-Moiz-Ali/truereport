import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';

/// Free-text notes section (T4, new — the legacy sheet had no notes
/// entry and always saved null notes): shown only when the item
/// allows free text (the server rejects notes otherwise); required
/// marker per config; char counter uses the combined en+ar length
/// (server rule) when the result rule sets a minimum. The field
/// edits the current locale's note slot.
class ItemNotesSection extends StatelessWidget {
  const ItemNotesSection({
    required this.controller,
    required this.notesController,
    required this.focusNode,
    required this.enabled,
    super.key,
  });

  final ItemAssessmentController controller;
  final TextEditingController notesController;
  final FocusNode focusNode;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final c = controller;
    if (!c.notesVisible) {
      return const SizedBox.shrink();
    }
    final required = c.item.noteRequirement == 'REQUIRED';
    final minChars = c.minNotesChars;
    final length = c.combinedNoteLength;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(title: t(TechnicianKeys.technicianNotes)),
        const SizedBox(height: TorqueTokens.s12),
        TorqueField(
          key: Key('item-notes-${c.noteLanguage}'),
          label: required
              ? '${t(TechnicianKeys.note)} *'
              : t(TechnicianKeys.note),
          controller: notesController,
          focusNode: focusNode,
          enabled: enabled,
          keyboardType: TextInputType.multiline,
          minLines: 3,
          maxLines: 6,
          helperText: minChars > 0
              ? t(TechnicianKeys.technicianNotesHint, {'count': minChars})
              : null,
        ),
        const SizedBox(height: TorqueTokens.s4),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(
            minChars > 0 ? '$length/$minChars' : '$length',
            key: const Key('item-notes-counter'),
            style: type.meta.copyWith(
              color: length < minChars
                  ? TorquePalette.warning
                  : TorquePalette.muted,
            ),
          ),
        ),
      ],
    );
  }
}
