import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'option_sets_logic.dart';

/// "None" row: clears the field's option set.
class PickerNoneRow extends StatelessWidget {
  const PickerNoneRow({super.key, required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: const Key('issue-field-picker-none'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 8,
            vertical: 10,
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.check_circle_rounded : Icons.block_rounded,
                size: 18,
                color: selected ? PtPalette.accent : PtPalette.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings(PlatformAdminKeys.labelEvidenceTypeNone),
                  style: type.body.copyWith(color: PtPalette.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Set identity row: name, code, kind and lock badges, and the capability-
/// gated inline value creation.
class PickerSetHeader extends StatelessWidget {
  const PickerSetHeader({
    super.key,
    required this.set,
    required this.selected,
    required this.fieldScoped,
    required this.languageCode,
    required this.onSelect,
    this.onAddValue,
  });

  final OptionSet set;
  final bool selected;
  final bool fieldScoped;
  final String languageCode;
  final VoidCallback onSelect;
  final VoidCallback? onAddValue;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    return Material(
      color: selected ? PtPalette.accentSoft : Colors.transparent,
      child: InkWell(
        key: Key('issue-field-picker-set-${set.code}'),
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 18,
                    color: selected ? PtPalette.accent : PtPalette.muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          optionSetTitle(set, languageCode),
                          style: type.cardTitle,
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            set.code,
                            style: type.micro.copyWith(color: PtPalette.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onAddValue != null)
                    PtIconButton(
                      key: Key('issue-field-picker-add-value-${set.code}'),
                      icon: Icons.add_rounded,
                      semanticLabel: strings(
                        PlatformAdminKeys.buttonOptionValueAdd,
                      ),
                      onPressed: onAddValue,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 28),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    PtPill(
                      label: optionSetKindLabel(strings, set.kind),
                      tone: PtTone.info,
                      showDot: false,
                    ),
                    PtPill(
                      label: '${set.effectiveValuesCount}',
                      showDot: false,
                    ),
                    if (isSystemOptionSet(set))
                      PtPill(
                        label: strings(
                          PlatformAdminKeys.optionSetsBackendDefinedBadge,
                        ),
                        tone: PtTone.info,
                        showDot: false,
                      ),
                    if (fieldScoped)
                      PtPill(label: set.domainKey, showDot: false),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One selectable option value; picking it selects its set.
class PickerValueRow extends StatelessWidget {
  const PickerValueRow({
    super.key,
    required this.setCode,
    required this.value,
    required this.languageCode,
    required this.onTap,
  });

  final String setCode;
  final OptionValue value;
  final String languageCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final localized = value.labelFor(languageCode).trim();
    final label = localized.isNotEmpty
        ? localized
        : (value.labelEn.trim().isNotEmpty ? value.labelEn : value.code);
    return InkWell(
      key: Key('issue-field-picker-value-$setCode-${value.code}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(40, 10, 16, 10),
        child: Row(
          children: [
            const Icon(
              Icons.radio_button_unchecked_rounded,
              size: 16,
              color: PtPalette.muted,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: type.body)),
            const SizedBox(width: 8),
            Flexible(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  value.code,
                  style: type.micro.copyWith(color: PtPalette.muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
