import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'item_presets.dart';

/// Values collected by the Advanced sections at creation time. Every preset
/// renders the same sections; the preset only changes the defaults.
@immutable
class ItemAdvancedValues {
  const ItemAdvancedValues({
    required this.safetyCritical,
    required this.multiPoint,
    required this.allowFreeTextNote,
    required this.maxTyreAgeYears,
    required this.evidenceRequirement,
    required this.noteRequirement,
    required this.minPhotos,
    required this.resultOptions,
    required this.standardSpec,
    required this.severityPolicy,
    required this.applicability,
  });

  final bool safetyCritical;
  final bool multiPoint;
  final bool allowFreeTextNote;
  final int? maxTyreAgeYears;
  final String evidenceRequirement;
  final String noteRequirement;
  final int minPhotos;

  /// Empty means "every selectable served result option".
  final List<String> resultOptions;
  final String standardSpec;
  final String severityPolicy;
  final String applicability;

  static ItemAdvancedValues defaults(ItemPreset preset) {
    final d = preset.defaults;
    return ItemAdvancedValues(
      safetyCritical: d.safetyCritical,
      multiPoint: d.multiPoint,
      allowFreeTextNote: d.allowFreeTextNote,
      maxTyreAgeYears: d.maxTyreAgeYears,
      evidenceRequirement: d.evidenceRequirement,
      noteRequirement: d.noteRequirement,
      minPhotos: d.minPhotos,
      resultOptions: d.resultOptions,
      standardSpec: '',
      severityPolicy: '{}',
      applicability: '{}',
    );
  }
}

/// Expandable Advanced sections shown inside every preset. No fifth preset:
/// multi-point, tyre age, equipment/sensors, result options, evidence policy
/// and standard spec all stay reachable here.
class ItemCreateAdvancedCard extends ConsumerStatefulWidget {
  const ItemCreateAdvancedCard({
    super.key,
    required this.preset,
    required this.unitField,
    required this.sensorField,
    this.initiallyOpen = false,
  });

  final ItemPreset preset;
  final Widget unitField;
  final Widget sensorField;
  final bool initiallyOpen;

  @override
  ConsumerState<ItemCreateAdvancedCard> createState() =>
      ItemCreateAdvancedCardState();
}

class ItemCreateAdvancedCardState
    extends ConsumerState<ItemCreateAdvancedCard> {
  late bool _open;
  bool _behaviourOpen = true;
  bool _measurementOpen = true;
  bool _resultsOpen = false;
  bool _metadataOpen = false;

  late bool _safetyCritical;
  late bool _multiPoint;
  late bool _allowFreeTextNote;
  late String _evidenceRequirement;
  late final TextEditingController _tyreAge;
  late final TextEditingController _minPhotos;
  late final TextEditingController _standardSpec;
  Set<String>? _resultOptions;
  final Set<String> _touched = <String>{};
  String? _tyreAgeError;
  String? _minPhotosError;

  @override
  void initState() {
    super.initState();
    _tyreAge = TextEditingController();
    _minPhotos = TextEditingController();
    _standardSpec = TextEditingController();
    _open = widget.initiallyOpen || widget.preset.defaults.advancedOpen;
    _evidenceRequirement = 'NONE';
    _applyDefaults(widget.preset.defaults, force: true);
  }

  @override
  void didUpdateWidget(covariant ItemCreateAdvancedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preset != widget.preset) {
      _applyDefaults(widget.preset.defaults);
      _open = widget.preset.defaults.advancedOpen;
    }
  }

  void _applyDefaults(ItemPresetDefaults d, {bool force = false}) {
    void set(String name, VoidCallback apply) {
      if (force || !_touched.contains(name)) apply();
    }

    set('safety', () => _safetyCritical = d.safetyCritical);
    set('multipoint', () => _multiPoint = d.multiPoint);
    set('freetext', () => _allowFreeTextNote = d.allowFreeTextNote);
    set('evidence', () => _evidenceRequirement = d.evidenceRequirement);
    set('minPhotos', () => _minPhotos.text = d.minPhotos.toString());
    set('tyreAge', () => _tyreAge.text = d.maxTyreAgeYears?.toString() ?? '');
    set(
      'resultOptions',
      () => _resultOptions = d.resultOptions.isEmpty
          ? null
          : d.resultOptions.toSet(),
    );
  }

  ItemAdvancedValues get values => ItemAdvancedValues(
    safetyCritical: _safetyCritical,
    multiPoint: _multiPoint,
    allowFreeTextNote: _allowFreeTextNote,
    maxTyreAgeYears: int.tryParse(_tyreAge.text.trim()),
    evidenceRequirement: _evidenceRequirement,
    noteRequirement: widget.preset.defaults.noteRequirement,
    minPhotos: int.tryParse(_minPhotos.text.trim()) ?? 0,
    resultOptions: _resultOptions?.toList(growable: false) ?? const <String>[],
    standardSpec: _standardSpec.text.trim(),
    severityPolicy: '{}',
    applicability: '{}',
  );

  bool validate() {
    final strings = ref.read(uiStringsProvider);
    final tyreRaw = _tyreAge.text.trim();
    final tyre = tyreRaw.isEmpty ? null : int.tryParse(tyreRaw);
    final photosRaw = _minPhotos.text.trim();
    final photos = photosRaw.isEmpty ? 0 : int.tryParse(photosRaw);
    final tyreError = tyreRaw.isNotEmpty && (tyre == null || tyre < 0)
        ? strings(CommonKeys.validationRequired)
        : null;
    final photosError = photosRaw.isNotEmpty && (photos == null || photos < 0)
        ? strings(CommonKeys.validationRequired)
        : null;
    setState(() {
      _tyreAgeError = tyreError;
      _minPhotosError = photosError;
      if (tyreError != null || photosError != null) {
        _open = true;
        _measurementOpen = true;
        _resultsOpen = true;
      }
    });
    return tyreError == null && photosError == null;
  }

  @override
  void dispose() {
    _tyreAge.dispose();
    _minPhotos.dispose();
    _standardSpec.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final measurementInMain = widget.preset.defaults.showsMeasurement;

    return PtSurface(
      key: const Key('item-new-advanced-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const Key('item-new-advanced-toggle'),
            onTap: () => setState(() => _open = !_open),
            borderRadius: BorderRadius.circular(PtShape.control),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strings(PlatformAdminKeys.sectionItemCreateOptional),
                        style: type.panelTitle,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings(
                          PlatformAdminKeys.sectionItemCreateOptionalBody,
                        ),
                        style: type.meta,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: PtPalette.muted,
                ),
              ],
            ),
          ),
          if (_open) ...[
            const SizedBox(height: 16),
            _AdvancedSection(
              key: const Key('item-new-advanced-behaviour'),
              toggleKey: const Key('item-new-advanced-behaviour-toggle'),
              title: strings(PlatformAdminKeys.sectionItemAdvanced),
              open: _behaviourOpen,
              onToggle: () => setState(() => _behaviourOpen = !_behaviourOpen),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ToggleChip(
                    key: const Key('item-new-toggle-safety'),
                    label: strings(PlatformAdminKeys.badgeSafetyCritical),
                    selected: _safetyCritical,
                    onTap: () {
                      _touched.add('safety');
                      setState(() => _safetyCritical = !_safetyCritical);
                    },
                  ),
                  _ToggleChip(
                    key: const Key('item-new-toggle-multipoint'),
                    label: strings(PlatformAdminKeys.fieldItemMultiPoint),
                    selected: _multiPoint,
                    onTap: () {
                      _touched.add('multipoint');
                      setState(() => _multiPoint = !_multiPoint);
                    },
                  ),
                  _ToggleChip(
                    key: const Key('item-new-toggle-freetext'),
                    label: strings(PlatformAdminKeys.fieldItemAllowFreeText),
                    selected: _allowFreeTextNote,
                    onTap: () {
                      _touched.add('freetext');
                      setState(() => _allowFreeTextNote = !_allowFreeTextNote);
                    },
                  ),
                ],
              ),
            ),
            _AdvancedSection(
              key: const Key('item-new-advanced-measurement'),
              toggleKey: const Key('item-new-advanced-measurement-toggle'),
              title: strings(PlatformAdminKeys.sectionItemMeasurementBands),
              open: _measurementOpen,
              onToggle: () =>
                  setState(() => _measurementOpen = !_measurementOpen),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!measurementInMain) ...[
                    widget.unitField,
                    const SizedBox(height: 16),
                    widget.sensorField,
                    const SizedBox(height: 16),
                  ],
                  PtField(
                    key: const Key('item-new-tyre-age'),
                    label: strings(PlatformAdminKeys.fieldItemMaxTyreAge),
                    controller: _tyreAge,
                    errorText: _tyreAgeError,
                  ),
                ],
              ),
            ),
            _AdvancedSection(
              key: const Key('item-new-advanced-results'),
              toggleKey: const Key('item-new-advanced-results-toggle'),
              title: strings(PlatformAdminKeys.sectionItemEvidenceRules),
              open: _resultsOpen,
              onToggle: () => setState(() => _resultsOpen = !_resultsOpen),
              child: _ResultsSection(
                strings: strings,
                resultOptions: _resultOptions,
                evidenceRequirement: _evidenceRequirement,
                minPhotosController: _minPhotos,
                minPhotosError: _minPhotosError,
                onResultToggled: (code, served) {
                  _touched.add('resultOptions');
                  setState(() {
                    final next = Set<String>.from(_resultOptions ?? served);
                    if (!next.remove(code)) next.add(code);
                    _resultOptions = next;
                  });
                },
                onEvidenceChanged: (value) {
                  _touched.add('evidence');
                  setState(() => _evidenceRequirement = value);
                },
              ),
            ),
            _AdvancedSection(
              key: const Key('item-new-advanced-metadata'),
              toggleKey: const Key('item-new-advanced-metadata-toggle'),
              title: strings(PlatformAdminKeys.auditMetadata),
              open: _metadataOpen,
              onToggle: () => setState(() => _metadataOpen = !_metadataOpen),
              child: PtField(
                key: const Key('item-new-standard-spec'),
                label: strings(PlatformAdminKeys.fieldItemStandardSpecEn),
                controller: _standardSpec,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultsSection extends ConsumerWidget {
  const _ResultsSection({
    required this.strings,
    required this.resultOptions,
    required this.evidenceRequirement,
    required this.minPhotosController,
    required this.minPhotosError,
    required this.onResultToggled,
    required this.onEvidenceChanged,
  });

  final UiStrings strings;
  final Set<String>? resultOptions;
  final String evidenceRequirement;
  final TextEditingController minPhotosController;
  final String? minPhotosError;
  final void Function(String code, Set<String> served) onResultToggled;
  final ValueChanged<String> onEvidenceChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records =
        ref.watch(enumsProvider('result')).asData?.value ??
        const <ReferenceRecord>[];
    final served = <String>[
      for (final record in records)
        if (record.selectable) record.code,
    ];
    final selected = resultOptions ?? served.toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          strings(PlatformAdminKeys.stepItemIssueOptions),
          style: context.ptType.meta.copyWith(color: PtPalette.ink),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final code in served)
              _ToggleChip(
                key: Key('item-new-result-$code'),
                label: code,
                selected: selected.contains(code),
                onTap: () => onResultToggled(code, served.toSet()),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _AdvancedDropdown(
          key: const Key('item-new-evidence-requirement'),
          label: strings(PlatformAdminKeys.stepItemEvidence),
          value: evidenceRequirement,
          options: const <String>[
            'NONE',
            'OPTIONAL',
            'REQUIRED',
            'REQUIRED_MIN_N',
          ],
          onChanged: onEvidenceChanged,
        ),
        const SizedBox(height: 16),
        PtField(
          key: const Key('item-new-min-photos'),
          label: strings(PlatformAdminKeys.fieldEvidenceMinPhotos),
          controller: minPhotosController,
          errorText: minPhotosError,
        ),
      ],
    );
  }
}

class _AdvancedDropdown extends StatelessWidget {
  const _AdvancedDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.meta.copyWith(color: PtPalette.ink)),
        const SizedBox(height: 6),
        SizedBox(
          height: 48,
          child: DropdownButtonFormField<String>(
            initialValue: options.contains(value) ? value : options.first,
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
                borderSide: const BorderSide(color: PtPalette.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PtShape.field),
                borderSide: const BorderSide(color: PtPalette.focus, width: 2),
              ),
            ),
            items: [
              for (final option in options)
                DropdownMenuItem<String>(value: option, child: Text(option)),
            ],
            onChanged: (next) {
              if (next != null) onChanged(next);
            },
          ),
        ),
      ],
    );
  }
}

class _AdvancedSection extends StatelessWidget {
  const _AdvancedSection({
    required this.title,
    required this.open,
    required this.onToggle,
    required this.child,
    this.toggleKey,
    super.key,
  });

  final String title;
  final bool open;
  final VoidCallback onToggle;
  final Widget child;
  final Key? toggleKey;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: toggleKey,
            onTap: onToggle,
            borderRadius: BorderRadius.circular(PtShape.control),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: type.body.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Icon(
                    open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: PtPalette.muted,
                  ),
                ],
              ),
            ),
          ),
          if (open) ...[
            const SizedBox(height: 8),
            child,
            const SizedBox(height: 8),
          ],
          const Divider(height: 16),
        ],
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Material(
      color: selected ? PtPalette.accentSoft : PtPalette.card,
      borderRadius: BorderRadius.circular(PtShape.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PtShape.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PtShape.pill),
            border: Border.all(
              color: selected ? PtPalette.accent : PtPalette.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 16,
                color: selected ? PtPalette.accent : PtPalette.muted,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: type.meta.copyWith(
                  color: selected ? PtPalette.accent : PtPalette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
