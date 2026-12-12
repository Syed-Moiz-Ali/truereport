import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';

/// Matches [raw] to an active [OptionValue] in [units] by label or code,
/// returning the canonical stored label (or `null` when legacy/unmatched).
OptionValue? matchMeasurementUnit(String raw, List<OptionValue> units) {
  final needle = raw.trim().toLowerCase();
  if (needle.isEmpty) return null;
  for (final u in units) {
    if (u.label.trim().toLowerCase() == needle ||
        u.code.trim().toLowerCase() == needle) {
      return u;
    }
  }
  return null;
}

/// Canonical stored string for a measurement unit option value (`label` when
/// present, else `code`).
String storedMeasurementUnitValue(OptionValue value) =>
    value.label.trim().isNotEmpty ? value.label.trim() : value.code.trim();

/// Matches [raw] to an active [PlatformEquipment] in [items] by label or code.
PlatformEquipment? matchEquipmentTool(
  String raw,
  List<PlatformEquipment> items,
) {
  final needle = raw.trim().toLowerCase();
  if (needle.isEmpty) return null;
  for (final item in items) {
    if (item.displayLabel.toLowerCase() == needle ||
        item.labelEn.trim().toLowerCase() == needle ||
        item.code.trim().toLowerCase() == needle) {
      return item;
    }
  }
  return null;
}

/// Dropdown backed by the `UNIT` option set's ACTIVE values.
///
/// Legacy values not present in the catalog remain selectable until replaced
/// and surface a warning pill.
class MeasurementUnitPicker extends ConsumerWidget {
  const MeasurementUnitPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final languageCode = Localizations.localeOf(context).languageCode;
    final unitsAsync = ref.watch(measurementUnitsProvider);
    final units = unitsAsync.asData?.value ?? const <OptionValue>[];
    final loaded = unitsAsync.hasValue;
    final trimmed = value.trim();
    final matched = matchMeasurementUnit(trimmed, units);
    final isLegacy = loaded && trimmed.isNotEmpty && matched == null;
    final effectiveValue = matched != null
        ? storedMeasurementUnitValue(matched)
        : trimmed;

    final items = <DropdownMenuItem<String>>[
      DropdownMenuItem<String>(
        value: '',
        child: Text(
          strings(PlatformAdminKeys.labelEvidenceTypeNone),
          style: type.body.copyWith(color: PtPalette.muted),
        ),
      ),
      if (isLegacy)
        DropdownMenuItem<String>(
          value: trimmed,
          child: Text(trimmed, overflow: TextOverflow.ellipsis),
        ),
      for (final unit in units)
        DropdownMenuItem<String>(
          value: storedMeasurementUnitValue(unit),
          child: Text(
            unit.labelFor(languageCode).isNotEmpty
                ? unit.labelFor(languageCode)
                : storedMeasurementUnitValue(unit),
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings(PlatformAdminKeys.fieldItemMeasurementUnit),
          style: type.meta.copyWith(color: PtPalette.ink),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          key: const Key('item-unit-dropdown'),
          initialValue: items.any((i) => i.value == effectiveValue)
              ? effectiveValue
              : '',
          isExpanded: true,
          style: type.body,
          decoration: InputDecoration(
            filled: true,
            fillColor: PtPalette.card,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(PtShape.field),
              borderSide: BorderSide(
                color: isLegacy ? PtPalette.warning : PtPalette.border,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(PtShape.field),
              borderSide: const BorderSide(color: PtPalette.focus, width: 2),
            ),
          ),
          items: items,
          onChanged: enabled ? (v) => onChanged(v ?? '') : null,
        ),
        if (isLegacy) ...[
          const SizedBox(height: 6),
          PtPill(
            key: const Key('item-legacy-unit-warning'),
            label: strings(PlatformAdminKeys.legacyUnitPickFromList),
            tone: PtTone.warning,
          ),
        ],
      ],
    );
  }
}

/// Searchable equipment/tool picker backed by [equipmentProvider].
///
/// Stores the equipment's human-readable label in `sensorTool` for display in
/// the technician app; legacy text values show a warning pill until replaced.
class EquipmentToolPicker extends ConsumerWidget {
  const EquipmentToolPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;

  Future<void> _openSheet(
    BuildContext context,
    WidgetRef ref,
    List<PlatformEquipment> catalog,
  ) async {
    final strings = ref.read(uiStringsProvider);
    final selected = await showPtModal<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EquipmentPickerSheet(
        catalog: catalog,
        current: value.trim(),
        title: strings(PlatformAdminKeys.fieldItemSensorTool),
        noneLabel: strings(PlatformAdminKeys.labelEvidenceTypeNone),
        searchHint: strings(CommonKeys.filterSearch),
      ),
    );
    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final equipmentAsync = ref.watch(equipmentProvider);
    final catalog = equipmentAsync.asData?.value ?? const <PlatformEquipment>[];
    final loaded = equipmentAsync.hasValue;
    final trimmed = value.trim();
    final matched = matchEquipmentTool(trimmed, catalog);
    final isLegacy = loaded && trimmed.isNotEmpty && matched == null;
    final displayText = matched != null
        ? matched.displayLabel
        : (trimmed.isNotEmpty
              ? trimmed
              : strings(PlatformAdminKeys.labelEvidenceTypeNone));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings(PlatformAdminKeys.fieldItemSensorTool),
          style: type.meta.copyWith(color: PtPalette.ink),
        ),
        const SizedBox(height: 6),
        Material(
          color: PtPalette.card,
          borderRadius: BorderRadius.circular(PtShape.field),
          child: InkWell(
            key: const Key('item-tool-picker'),
            borderRadius: BorderRadius.circular(PtShape.field),
            onTap: enabled ? () => _openSheet(context, ref, catalog) : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PtShape.field),
                border: Border.all(
                  color: isLegacy ? PtPalette.warning : PtPalette.border,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      displayText,
                      overflow: TextOverflow.ellipsis,
                      style: trimmed.isEmpty
                          ? type.body.copyWith(color: PtPalette.muted)
                          : type.body,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_drop_down_rounded,
                    color: PtPalette.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isLegacy) ...[
          const SizedBox(height: 6),
          PtPill(
            key: const Key('item-legacy-tool-warning'),
            label: strings(PlatformAdminKeys.legacyToolPickFromList),
            tone: PtTone.warning,
          ),
        ],
      ],
    );
  }
}

class _EquipmentPickerSheet extends StatefulWidget {
  const _EquipmentPickerSheet({
    required this.catalog,
    required this.current,
    required this.title,
    required this.noneLabel,
    required this.searchHint,
  });

  final List<PlatformEquipment> catalog;
  final String current;
  final String title;
  final String noneLabel;
  final String searchHint;

  @override
  State<_EquipmentPickerSheet> createState() => _EquipmentPickerSheetState();
}

class _EquipmentPickerSheetState extends State<_EquipmentPickerSheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final filtered = widget.catalog
        .where((item) {
          if (_query.isEmpty) return true;
          final q = _query.toLowerCase();
          return item.displayLabel.toLowerCase().contains(q) ||
              item.code.toLowerCase().contains(q);
        })
        .toList(growable: false);

    return PtSheet(
      key: const Key('item-tool-picker-sheet'),
      title: widget.title,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PtField(
              key: const Key('item-tool-search'),
              label: widget.searchHint,
              controller: _search,
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: Material(
                type: MaterialType.transparency,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ListTile(
                      key: const Key('item-tool-none'),
                      title: Text(widget.noneLabel, style: type.body),
                      trailing: widget.current.isEmpty
                          ? const Icon(
                              Icons.check_rounded,
                              color: PtPalette.accent,
                            )
                          : null,
                      onTap: () => Navigator.of(context).pop(''),
                    ),
                    for (final item in filtered)
                      ListTile(
                        key: Key('item-tool-option-${item.code}'),
                        title: Text(item.displayLabel, style: type.body),
                        subtitle: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(item.code, style: type.micro),
                        ),
                        trailing:
                            item.displayLabel.toLowerCase() ==
                                widget.current.toLowerCase()
                            ? const Icon(
                                Icons.check_rounded,
                                color: PtPalette.accent,
                              )
                            : null,
                        onTap: () =>
                            Navigator.of(context).pop(item.displayLabel),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
