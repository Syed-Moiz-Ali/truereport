import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import '../checklist/checklist_status.dart';
import 'option_label.dart';

/// Callbacks the detail pane renders through capabilities.
typedef OptionSetActions = ({
  VoidCallback onEdit,
  VoidCallback onRetire,
  VoidCallback onDuplicate,
  VoidCallback onAddValue,
  ValueChanged<OptionValue> onEditValue,
  ValueChanged<OptionValue> onRetireValue,
  ValueChanged<OptionValue> onActivateValue,
  void Function(OptionValue, int) onMoveValue,
  VoidCallback onTranslations,
});

/// Values of one set with the per-value actions its capabilities allow.
class OptionValuesList extends StatelessWidget {
  const OptionValuesList({
    super.key,
    required this.set,
    required this.values,
    required this.actions,
    required this.busy,
  });

  final OptionSet set;
  final List<OptionValue> values;
  final OptionSetActions actions;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    final ordered = [...values]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    if (ordered.isEmpty) {
      return PtEmpty(
        key: const Key('option-values-empty'),
        icon: Icons.list_alt_rounded,
        title: strings(CommonKeys.emptyTitle),
        message: strings(PlatformAdminKeys.checklistOptionSetsEmptyValues),
        action: set.capabilities.canAddValue
            ? PtButton(
                label: strings(PlatformAdminKeys.buttonOptionValueAdd),
                variant: PtButtonVariant.tonal,
                onPressed: actions.onAddValue,
              )
            : null,
      );
    }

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
            Text('${ordered.length}', style: type.number),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < ordered.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          OptionValueRow(
            value: ordered[i],
            capabilities: set.capabilities,
            canMoveUp: i > 0,
            canMoveDown: i < ordered.length - 1,
            busy: busy,
            actions: actions,
          ),
        ],
      ],
    );
  }
}

/// One value row: label, stable code, status, and capability-gated actions.
class OptionValueRow extends ConsumerWidget {
  const OptionValueRow({
    super.key,
    required this.value,
    required this.capabilities,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.busy,
    required this.actions,
  });

  final OptionValue value;
  final OptionSetCapabilities capabilities;
  final bool canMoveUp;
  final bool canMoveDown;
  final bool busy;
  final OptionSetActions actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final active = value.status.trim().toUpperCase() == 'ACTIVE';
    final checklistRecords = ref.watch(statusesProvider('checklist')).value;
    final statusTone = ptToneFromString(
      referenceRecordForStatus(checklistRecords, value.status)?.tone,
    );

    return Padding(
      key: Key('option-value-row-${value.code}'),
      padding: const EdgeInsetsDirectional.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      optionValueLabel(strings, value),
                      style: type.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        value.code,
                        style: type.micro.copyWith(color: PtPalette.muted),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (capabilities.canReorderValues) ...[
                    PtIconButton(
                      key: Key('option-value-move-up-${value.code}'),
                      icon: Icons.arrow_upward_rounded,
                      semanticLabel: strings(CommonKeys.buttonMoveUp),
                      onPressed: !busy && canMoveUp
                          ? () => actions.onMoveValue(value, -1)
                          : null,
                    ),
                    PtIconButton(
                      key: Key('option-value-move-down-${value.code}'),
                      icon: Icons.arrow_downward_rounded,
                      semanticLabel: strings(CommonKeys.buttonMoveDown),
                      onPressed: !busy && canMoveDown
                          ? () => actions.onMoveValue(value, 1)
                          : null,
                    ),
                  ],
                  if (capabilities.canEditValue)
                    PtIconButton(
                      key: Key('option-value-edit-${value.code}'),
                      icon: Icons.edit_outlined,
                      semanticLabel: strings(CommonKeys.buttonEdit),
                      onPressed: busy ? null : () => actions.onEditValue(value),
                    ),
                  if (capabilities.canRetireValue)
                    PtIconButton(
                      key: Key(
                        active
                            ? 'option-value-retire-${value.code}'
                            : 'option-value-activate-${value.code}',
                      ),
                      icon: active
                          ? Icons.block_outlined
                          : Icons.check_circle_outlined,
                      semanticLabel: strings(
                        active
                            ? PlatformAdminKeys.buttonRetire
                            : PlatformAdminKeys.buttonContentActivate,
                      ),
                      onPressed: busy
                          ? null
                          : () => active
                                ? actions.onRetireValue(value)
                                : actions.onActivateValue(value),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PtPill(
                label: checklistStatusLabel(ref, value.status),
                tone: statusTone,
              ),
              if (value.tone.isNotEmpty)
                PtPill(
                  label: optionToneLabel(strings, value.tone),
                  tone: optionTone(value.tone),
                  showDot: false,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Localized label of a served tone token.
String optionToneLabel(UiStrings strings, String raw) => strings(switch (raw
    .trim()
    .toLowerCase()) {
  'success' || 'good' || 'positive' => PlatformAdminKeys.referenceToneSuccess,
  'warning' || 'warn' || 'attention' => PlatformAdminKeys.referenceToneWarning,
  'danger' || 'error' || 'critical' => PlatformAdminKeys.referenceToneDanger,
  'info' => PlatformAdminKeys.referenceToneInfo,
  _ => PlatformAdminKeys.referenceToneNeutral,
});

/// Kit tone of a served tone token.
PtTone optionTone(String raw) => switch (raw.trim().toLowerCase()) {
  'success' || 'good' || 'positive' => PtTone.success,
  'warning' || 'warn' || 'attention' => PtTone.warning,
  'danger' || 'error' || 'critical' => PtTone.danger,
  'info' => PtTone.info,
  _ => PtTone.neutral,
};
