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
          const PtPill(
            key: Key('item-legacy-unit-warning'),
            label: 'Legacy unit — pick from the list',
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
    final selected = await showModalBottomSheet<String>(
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
          const PtPill(
            key: Key('item-legacy-tool-warning'),
            label: 'Legacy tool — pick from the list',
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
    final filtered = widget.catalog.where((item) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return item.displayLabel.toLowerCase().contains(q) ||
          item.code.toLowerCase().contains(q);
    }).toList(growable: false);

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
                        ? const Icon(Icons.check_rounded, color: PtPalette.accent)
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
                      trailing: item.displayLabel.toLowerCase() ==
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

/// Guide image picker backed by [guideImagesProvider] and
/// [guideImageContentProvider]. Never exposes a free-text ID field.
class GuideImagePicker extends ConsumerWidget {
  const GuideImagePicker({
    super.key,
    required this.guideImageId,
    required this.onChanged,
    this.enabled = true,
  });

  final String guideImageId;
  final ValueChanged<String> onChanged;
  final bool enabled;

  String _guideImageTitle(UiStrings strings) {
    final raw = strings(PlatformAdminKeys.sectionItemGuideImage);
    return raw.endsWith(' ID') ? raw.substring(0, raw.length - 3) : raw;
  }

  Future<void> _openSheet(BuildContext context, WidgetRef ref) async {
    final strings = ref.read(uiStringsProvider);
    final images =
        ref.read(guideImagesProvider).asData?.value ??
        const <PlatformGuideImage>[];
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _GuideImagePickerSheet(
        images: images,
        currentId: guideImageId.trim(),
        title: _guideImageTitle(strings),
        noneLabel: strings(PlatformAdminKeys.labelEvidenceTypeNone),
      ),
    );
    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final images =
        ref.watch(guideImagesProvider).asData?.value ??
        const <PlatformGuideImage>[];
    final trimmed = guideImageId.trim();
    final selected = images.where((g) => g.id == trimmed).firstOrNull;
    final label = selected != null
        ? (selected.displayAlt.isNotEmpty ? selected.displayAlt : selected.id)
        : (trimmed.isNotEmpty
              ? trimmed
              : strings(PlatformAdminKeys.labelEvidenceTypeNone));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _guideImageTitle(strings),
          style: type.meta.copyWith(color: PtPalette.ink),
        ),
        const SizedBox(height: 6),
        PtSurface(
          tone: PtSurfaceTone.sunken,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              if (trimmed.isNotEmpty) ...[
                _GuideThumbnail(imageId: trimmed, size: 40),
                const SizedBox(width: 12),
              ] else ...[
                const Icon(
                  Icons.image_outlined,
                  size: 20,
                  color: PtPalette.muted,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: trimmed.isEmpty
                      ? type.body.copyWith(color: PtPalette.muted)
                      : type.body,
                ),
              ),
              const SizedBox(width: 10),
              PtButton(
                key: const Key('item-guide-image-pick'),
                label: strings(CommonKeys.buttonEdit),
                variant: PtButtonVariant.tonal,
                onPressed: enabled ? () => _openSheet(context, ref) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GuideThumbnail extends ConsumerWidget {
  const _GuideThumbnail({required this.imageId, required this.size});

  final String imageId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytesAsync = ref.watch(guideImageContentProvider(imageId));
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: size,
        height: size,
        color: PtPalette.card,
        child: bytesAsync.when(
          data: (bytes) => bytes.isEmpty
              ? const Icon(Icons.image_outlined, color: PtPalette.muted)
              : Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined, color: PtPalette.muted),
                ),
          loading: () => PtSkeleton(width: size, height: size, radius: 8),
          error: (_, _) =>
              const Icon(Icons.image_outlined, color: PtPalette.muted),
        ),
      ),
    );
  }
}

class _GuideImagePickerSheet extends StatelessWidget {
  const _GuideImagePickerSheet({
    required this.images,
    required this.currentId,
    required this.title,
    required this.noneLabel,
  });

  final List<PlatformGuideImage> images;
  final String currentId;
  final String title;
  final String noneLabel;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSheet(
      key: const Key('item-guide-image-sheet'),
      title: title,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: images.isEmpty
            ? PtEmpty(
                key: const Key('item-guide-images-empty'),
                icon: Icons.image_not_supported_outlined,
                title: title,
                message: 'No guide images uploaded yet',
              )
            : Material(
                type: MaterialType.transparency,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ListTile(
                      key: const Key('item-guide-image-none'),
                      leading: const Icon(Icons.block_rounded, color: PtPalette.muted),
                      title: Text(noneLabel, style: type.body),
                      trailing: currentId.isEmpty
                          ? const Icon(Icons.check_rounded, color: PtPalette.accent)
                          : null,
                      onTap: () => Navigator.of(context).pop(''),
                    ),
                    for (final img in images)
                      ListTile(
                        key: Key('item-guide-image-option-${img.id}'),
                        leading: _GuideThumbnail(imageId: img.id, size: 48),
                        title: Text(
                          img.displayAlt.isNotEmpty ? img.displayAlt : img.id,
                          style: type.body,
                        ),
                        trailing: img.id == currentId
                            ? const Icon(
                                Icons.check_rounded,
                                color: PtPalette.accent,
                              )
                            : null,
                        onTap: () => Navigator.of(context).pop(img.id),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
