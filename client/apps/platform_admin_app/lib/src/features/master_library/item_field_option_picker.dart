import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'item_field_option_picker_sheet.dart';
import 'option_sets_logic.dart';

export 'item_field_option_picker_logic.dart';

/// Opens the option-set picker; resolves to the chosen set code, `''` for
/// "none", or null when dismissed.
Future<String?> showIssueFieldOptionPicker({
  required BuildContext context,
  required String selectedCode,
  String? fieldId,
}) {
  return showPtModal<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => IssueFieldOptionPickerSheet(
      selectedCode: selectedCode,
      fieldId: fieldId,
    ),
  );
}

/// 48 px trigger mirroring [PtField]'s frame: label above, picker on tap.
class IssueFieldOptionPickerField extends StatelessWidget {
  const IssueFieldOptionPickerField({
    super.key,
    required this.label,
    required this.languageCode,
    required this.selectedSet,
    required this.selectedCode,
    required this.onTap,
    this.errorText,
  });

  final String label;
  final String languageCode;
  final OptionSet? selectedSet;
  final String selectedCode;
  final VoidCallback onTap;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    final name = selectedSet == null
        ? ''
        : optionSetTitle(selectedSet!, languageCode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.meta.copyWith(color: PtPalette.ink)),
        const SizedBox(height: 6),
        Semantics(
          button: true,
          label: label,
          child: Material(
            color: PtPalette.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(PtShape.field),
              side: BorderSide(
                color: errorText != null ? PtPalette.danger : PtPalette.border,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(PtShape.field),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: selectedCode.isEmpty
                            ? Text(
                                strings(
                                  PlatformAdminKeys.labelEvidenceTypeNone,
                                ),
                                style: type.body.copyWith(
                                  color: PtPalette.muted,
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    name.isEmpty ? selectedCode : name,
                                    style: type.body,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      selectedCode,
                                      style: type.micro.copyWith(
                                        color: PtPalette.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.expand_more_rounded,
                        size: 20,
                        color: PtPalette.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 4),
          Text(errorText!, style: type.micro.copyWith(color: PtPalette.danger)),
        ],
      ],
    );
  }
}
