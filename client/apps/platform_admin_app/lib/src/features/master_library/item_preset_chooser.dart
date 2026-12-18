import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'item_presets.dart';

/// C3-01 preset chooser: four configuration shortcuts over the one item
/// domain model. Advanced is not a fifth preset - every preset keeps the
/// expandable Advanced sections.
class ItemPresetChooser extends StatelessWidget {
  const ItemPresetChooser({
    super.key,
    required this.strings,
    required this.selected,
    required this.onSelected,
  });

  final UiStrings strings;
  final ItemPreset selected;
  final ValueChanged<ItemPreset> onSelected;

  static IconData _icon(ItemPreset preset) => switch (preset) {
    ItemPreset.visual => Icons.visibility_rounded,
    ItemPreset.measurement => Icons.straighten_rounded,
    ItemPreset.functional => Icons.toggle_on_rounded,
    ItemPreset.checklist => Icons.checklist_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSurface(
      key: const Key('item-new-preset-card'),
      header: Text(
        strings(PlatformAdminKeys.sectionItemBasics),
        style: type.panelTitle,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 760
              ? 4
              : constraints.maxWidth >= 420
              ? 2
              : 1;
          const gap = 12.0;
          final cardWidth =
              (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final preset in ItemPreset.values)
                SizedBox(
                  width: cardWidth,
                  child: _PresetCard(
                    key: Key('item-new-preset-${preset.slug}'),
                    icon: _icon(preset),
                    title: preset.title(strings),
                    selected: preset == selected,
                    onTap: () => onSelected(preset),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

extension ItemPresetCopy on ItemPreset {
  /// Reuses the existing step vocabulary: the preset only reshapes the same
  /// editor steps, so no new copy is introduced while ARB is frozen.
  String title(UiStrings strings) => switch (this) {
    ItemPreset.visual => strings(PlatformAdminKeys.stepItemEvidence),
    ItemPreset.measurement => strings(PlatformAdminKeys.stepItemMeasurements),
    ItemPreset.functional => strings(PlatformAdminKeys.stepItemIssueOptions),
    ItemPreset.checklist => strings(PlatformAdminKeys.tabOptionSetsChecklist),
  };
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: Material(
        color: selected ? PtPalette.accentSoft : PtPalette.card,
        borderRadius: BorderRadius.circular(PtShape.control),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(PtShape.control),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PtShape.control),
              border: Border.all(
                color: selected ? PtPalette.accent : PtPalette.border,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? PtPalette.accent : PtPalette.ink,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: type.cardTitle.copyWith(
                      color: selected ? PtPalette.accent : PtPalette.ink,
                    ),
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: PtPalette.accent,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
