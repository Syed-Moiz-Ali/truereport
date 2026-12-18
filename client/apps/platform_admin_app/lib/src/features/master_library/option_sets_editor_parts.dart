import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';

/// Active/Draft checkbox shared by the create and edit set sheets.
class OptionSetActiveToggle extends StatelessWidget {
  const OptionSetActiveToggle({
    super.key,
    required this.active,
    required this.onChanged,
  });

  final bool active;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    return InkWell(
      key: const Key('option-set-active'),
      onTap: () => onChanged(!active),
      borderRadius: BorderRadius.circular(PtShape.control),
      child: Row(
        children: [
          Checkbox(
            value: active,
            onChanged: (value) => onChanged(value ?? false),
          ),
          const SizedBox(width: 4),
          Text(
            strings(PlatformAdminKeys.checklistStatusActive),
            style: type.body,
          ),
        ],
      ),
    );
  }
}

/// Read-only code line with an optional inline error.
class OptionSetCodeLine extends StatelessWidget {
  const OptionSetCodeLine({
    super.key,
    required this.label,
    required this.code,
    required this.codeKey,
    this.error,
  });

  final String label;
  final String code;
  final Key codeKey;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: type.meta)),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                code.isEmpty ? '—' : code,
                key: codeKey,
                style: type.meta.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(error!, style: type.micro.copyWith(color: PtPalette.danger)),
        ],
      ],
    );
  }
}

/// One name-translation field per bundled non-source language.
class OptionSetTranslationsEditor extends StatelessWidget {
  const OptionSetTranslationsEditor({super.key, required this.controllers});

  final Map<String, TextEditingController> controllers;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          strings(PlatformAdminKeys.pageTranslationReviewTitle),
          style: type.meta,
        ),
        const SizedBox(height: 8),
        for (final language in bundledLanguages)
          if (controllers.containsKey(language.code))
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 10),
              child: PtField(
                key: Key('option-set-translation-${language.code}'),
                label: language.nativeName,
                controller: controllers[language.code],
              ),
            ),
      ],
    );
  }
}

/// One value being authored in the create sheet.
class OptionSetDraftValueRow {
  OptionSetDraftValueRow() : label = TextEditingController();

  final TextEditingController label;
  String? error;

  void dispose() => label.dispose();
}

/// Ordered values editor of the create sheet.
class OptionSetValuesEditor extends StatelessWidget {
  const OptionSetValuesEditor({
    super.key,
    required this.rows,
    required this.onAdd,
    required this.onRemove,
    required this.onMove,
    this.error,
  });

  final List<OptionSetDraftValueRow> rows;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final void Function(int index, int delta) onMove;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings(PlatformAdminKeys.sectionOptionSetValues),
                style: type.meta,
              ),
            ),
            PtButton(
              key: const Key('option-set-draft-value-add'),
              label: strings(PlatformAdminKeys.buttonOptionValueAdd),
              variant: PtButtonVariant.ghost,
              icon: Icons.add_rounded,
              onPressed: onAdd,
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(error!, style: type.micro.copyWith(color: PtPalette.danger)),
        ],
        for (var i = 0; i < rows.length; i++)
          Padding(
            key: Key('option-set-draft-value-$i'),
            padding: const EdgeInsetsDirectional.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: PtField(
                    label:
                        '${strings(PlatformAdminKeys.fieldOptionValueLabel)} ${i + 1}',
                    controller: rows[i].label,
                    errorText: rows[i].error,
                  ),
                ),
                const SizedBox(width: 4),
                PtIconButton(
                  icon: Icons.arrow_upward_rounded,
                  semanticLabel: strings(CommonKeys.buttonMoveUp),
                  onPressed: i > 0 ? () => onMove(i, -1) : null,
                ),
                PtIconButton(
                  icon: Icons.arrow_downward_rounded,
                  semanticLabel: strings(CommonKeys.buttonMoveDown),
                  onPressed: i < rows.length - 1 ? () => onMove(i, 1) : null,
                ),
                PtIconButton(
                  icon: Icons.delete_outline_rounded,
                  semanticLabel: strings(CommonKeys.buttonDelete),
                  onPressed: () => onRemove(i),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
