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
import 'option_sets_logic.dart';

/// Scannable rows of the Inspection Options listing.
///
/// Rows are pure selection: every action lives in the detail pane so the
/// list stays readable and capability-driven controls never crowd it.
class OptionSetsList extends ConsumerWidget {
  const OptionSetsList({
    super.key,
    required this.sets,
    required this.selectedId,
    required this.languageCode,
    required this.onSelect,
    this.showSelection = true,
  });

  final List<OptionSet> sets;
  final String? selectedId;
  final String languageCode;
  final ValueChanged<OptionSet> onSelect;
  final bool showSelection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PtSurface(
      key: const Key('option-sets-list'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sets.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            OptionSetRow(
              set: sets[i],
              selected: showSelection && sets[i].id == selectedId,
              languageCode: languageCode,
              onTap: () => onSelect(sets[i]),
            ),
          ],
        ],
      ),
    );
  }
}

/// One listing row: identity first, then the badges that answer
/// "what is this, is it live, is it locked, is it translated?".
class OptionSetRow extends ConsumerWidget {
  const OptionSetRow({
    super.key,
    required this.set,
    required this.selected,
    required this.languageCode,
    required this.onTap,
  });

  final OptionSet set;
  final bool selected;
  final String languageCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final checklistRecords = ref.watch(statusesProvider('checklist')).value;
    final statusTone = ptToneFromString(
      referenceRecordForStatus(checklistRecords, set.status)?.tone,
    );
    final kindLabel = switch (set.kind) {
      OptionSetKind.checklist => strings(
        PlatformAdminKeys.tabOptionSetsChecklist,
      ),
      OptionSetKind.status => strings(PlatformAdminKeys.tabOptionSetsStatuses),
      OptionSetKind.enumeration => strings(
        PlatformAdminKeys.tabOptionSetsEnums,
      ),
    };
    final translated = optionSetTranslatedLanguages(set);
    final targets = optionSetTranslationTargets;
    final system = isSystemOptionSet(set);

    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        key: Key('option-set-row-${set.code}'),
        color: selected ? PtPalette.accentSoft : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            optionSetTitle(set, languageCode),
                            style: type.cardTitle,
                          ),
                          const SizedBox(height: 2),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              set.code,
                              style: type.micro.copyWith(
                                color: PtPalette.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      size: 20,
                      color: selected ? PtPalette.accent : PtPalette.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PtPill(label: kindLabel, tone: PtTone.info, showDot: false),
                    PtPill(
                      label: checklistStatusLabel(ref, set.status),
                      tone: statusTone,
                    ),
                    PtPill(
                      label: '${set.effectiveValuesCount}',
                      showDot: false,
                    ),
                    if (system)
                      PtPill(
                        label: strings(
                          PlatformAdminKeys.optionSetsBackendDefinedBadge,
                        ),
                        tone: PtTone.info,
                        showDot: false,
                      ),
                    Tooltip(
                      message: strings(
                        PlatformAdminKeys.pageTranslationReviewTitle,
                      ),
                      child: PtPill(
                        label: '$translated/$targets',
                        tone: translated >= targets
                            ? PtTone.success
                            : PtTone.warning,
                        showDot: false,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
