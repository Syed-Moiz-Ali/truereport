import 'dart:math' as math;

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
import 'item_band_diagnostics.dart';
import 'item_parameter_pickers.dart';
import 'measurement_band_rules.dart';

/// Derives a read-only measurement band label from its bounds, direction, and unit.
String deriveBandLabel({
  required String direction,
  required double minValue,
  required double maxValue,
  required String unitCode,
}) {
  final unit = unitCode.trim();
  final minText = formatBandNumber(minValue);
  final maxText = formatBandNumber(maxValue);
  final upperDir = direction.trim().toUpperCase();

  final String range;
  if (upperDir == 'MIN' ||
      upperDir == 'AT_LEAST' ||
      upperDir == 'GTE' ||
      (upperDir == 'HIGHER_IS_BETTER' && minValue == maxValue)) {
    range = '>= $minText';
  } else if (upperDir == 'MAX' ||
      upperDir == 'AT_MOST' ||
      upperDir == 'LTE' ||
      (upperDir == 'LOWER_IS_BETTER' && minValue == maxValue)) {
    range = '<= $maxText';
  } else if (minValue == maxValue) {
    range = minText;
  } else {
    range = '$minText-$maxText';
  }
  return unit.isEmpty ? range : '$range $unit';
}

/// Derives the item's `standardSpec` string from its [bands].
///
/// Selects the `PASS` band per field (falling back to the first band for that
/// field) and joins multiple fields with `' / '`.
String deriveStandardSpec(List<MeasurementBand> bands) {
  if (bands.isEmpty) return '';
  final byField = <String, List<MeasurementBand>>{};
  for (final band in bands) {
    byField.putIfAbsent(band.fieldCode, () => <MeasurementBand>[]).add(band);
  }
  final parts = <String>[];
  for (final group in byField.values) {
    final chosen =
        group.where((b) => b.resultCode == 'PASS').firstOrNull ?? group.first;
    final label = deriveBandLabel(
      direction: chosen.direction,
      minValue: chosen.minValue,
      maxValue: chosen.maxValue,
      unitCode: chosen.unitCode,
    );
    if (label.isNotEmpty) {
      parts.add(label);
    }
  }
  return parts.join(' / ');
}

/// Returns `true` when `[minA, maxA]` overlaps `[minB, maxB]`.
bool bandsOverlap(double minA, double maxA, double minB, double maxB) {
  return (minA < maxB && minB < maxA) || (minA == minB && maxA == maxB);
}

/// Measurement bands editor step built with `Pt` primitives.
class MeasurementBandsSection extends ConsumerStatefulWidget {
  const MeasurementBandsSection({
    super.key,
    required this.bands,
    required this.issueFields,
    required this.defaultUnit,
    required this.editable,
    required this.onSave,
  });

  final List<MeasurementBand> bands;
  final List<IssueField> issueFields;
  final String defaultUnit;
  final bool editable;
  final Future<void> Function(List<MeasurementBand> bands) onSave;

  @override
  ConsumerState<MeasurementBandsSection> createState() =>
      MeasurementBandsSectionState();
}

class MeasurementBandsSectionState
    extends ConsumerState<MeasurementBandsSection> {
  late List<MeasurementBand> _bands;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bands = _normalize(widget.bands, sort: true);
  }

  @override
  void didUpdateWidget(covariant MeasurementBandsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.bands, widget.bands)) {
      _bands = _normalize(widget.bands, sort: true);
      _error = null;
    }
  }

  List<MeasurementBand> _normalize(
    List<MeasurementBand> source, {
    bool sort = false,
  }) {
    final ordered = [...source];
    if (sort) {
      ordered.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    }
    return [
      for (var i = 0; i < ordered.length; i++)
        MeasurementBand(
          fieldCode: ordered[i].fieldCode.trim().isEmpty
              ? 'MEASUREMENT'
              : ordered[i].fieldCode.trim(),
          unitCode: ordered[i].unitCode.trim(),
          direction: ordered[i].direction,
          minValue: ordered[i].minValue,
          maxValue: ordered[i].maxValue,
          resultCode: ordered[i].resultCode,
          sortOrder: i,
          label: deriveBandLabel(
            direction: ordered[i].direction,
            minValue: ordered[i].minValue,
            maxValue: ordered[i].maxValue,
            unitCode: ordered[i].unitCode,
          ),
        ),
    ];
  }

  List<IssueField> get _numericFields => widget.issueFields
      .where((f) => f.inputType == 'NUMBER' && f.unitSetCode.isNotEmpty)
      .toList(growable: false);

  /// Same rules the UI shows and the save enforces, from current providers.
  MeasurementBandReport _currentReport() {
    final unitsAsync = ref.read(measurementUnitsProvider);
    final units = unitsAsync.asData?.value ?? const <OptionValue>[];
    return analyzeMeasurementBands(
      bands: _bands,
      issueFields: widget.issueFields,
      servedUnits: {for (final unit in units) storedMeasurementUnitValue(unit)},
      unitsLoaded: unitsAsync.hasValue,
    );
  }

  String _fieldLabelFor(UiStrings strings, String fieldCode, String lang) {
    final field = widget.issueFields
        .where((f) => f.fieldCode == fieldCode)
        .firstOrNull;
    final localized = field?.labelFor(lang).trim() ?? '';
    if (localized.isNotEmpty) return localized;
    return fieldCode == 'MEASUREMENT'
        ? strings(PlatformAdminKeys.stepItemMeasurements)
        : fieldCode;
  }

  /// Opens the sheet to add a new measurement band.
  Future<void> addBand() async {
    if (!widget.editable) return;
    final created = await _openEditor(initial: null, editIndex: null);
    if (created == null || !mounted) return;
    setState(() {
      _bands = _normalize([..._bands, created]);
      _error = null;
    });
  }

  Future<void> _editBand(int index) async {
    if (!widget.editable) return;
    final updated = await _openEditor(initial: _bands[index], editIndex: index);
    if (updated == null || !mounted) return;
    setState(() {
      final next = [..._bands];
      next[index] = updated;
      _bands = _normalize(next);
      _error = null;
    });
  }

  void _removeBand(int index) {
    if (!widget.editable) return;
    setState(() {
      final next = [..._bands]..removeAt(index);
      _bands = _normalize(next);
      _error = null;
    });
  }

  void _moveBand(int index, int delta) {
    if (!widget.editable) return;
    final target = index + delta;
    if (target < 0 || target >= _bands.length) return;
    setState(() {
      final next = [..._bands];
      final item = next.removeAt(index);
      next.insert(target, item);
      _bands = _normalize(next);
      _error = null;
    });
  }

  Future<MeasurementBand?> _openEditor({
    required MeasurementBand? initial,
    required int? editIndex,
  }) {
    final directionRecords =
        ref.read(enumsProvider(measurementDirectionEnum)).value ??
        const <ReferenceRecord>[];
    final resultRecords =
        ref.read(enumsProvider('result')).value ?? const <ReferenceRecord>[];
    final units =
        ref.read(measurementUnitsProvider).asData?.value ??
        const <OptionValue>[];
    final otherBands = [
      for (var i = 0; i < _bands.length; i++)
        if (i != editIndex) _bands[i],
    ];
    return showPtModal<MeasurementBand>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MeasurementBandEditorSheet(
        initial: initial,
        numericFields: _numericFields,
        otherBands: otherBands,
        directionRecords: directionRecords,
        resultRecords: resultRecords,
        units: units,
        defaultUnit: widget.defaultUnit,
      ),
    );
  }

  /// Validates and saves the current list of measurement bands.
  ///
  /// Errors block the write (the server rejects the same list); warnings
  /// (gaps, legacy units, fields without a band) do not.
  Future<void> save() async {
    if (_saving || !widget.editable) return;
    final strings = ref.read(uiStringsProvider);

    if (_currentReport().hasErrors) {
      setState(
        () => _error = strings(
          PlatformAdminKeys.healthCheckMeasurementBandsDescription,
        ),
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = _normalize(_bands);
    try {
      await widget.onSave(payload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: PtPalette.accent,
          content: Text(
            strings(CommonKeys.buttonSave),
            style: context.ptType.body.copyWith(color: PtPalette.onAccent),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final languageCode = Localizations.localeOf(context).languageCode;
    final isDesktop = MediaQuery.sizeOf(context).width >= PtBreakpoints.tablet;
    final directionRecords = ref
        .watch(enumsProvider(measurementDirectionEnum))
        .value;
    final resultRecords = ref.watch(enumsProvider('result')).value;
    final unitsAsync = ref.watch(measurementUnitsProvider);
    final units = unitsAsync.asData?.value ?? const <OptionValue>[];
    final report = analyzeMeasurementBands(
      bands: _bands,
      issueFields: widget.issueFields,
      servedUnits: {for (final unit in units) storedMeasurementUnitValue(unit)},
      unitsLoaded: unitsAsync.hasValue,
    );
    final listLevel = report.listLevel;
    final bandErrors = report.errors.any((issue) => issue.bandIndex != null);
    final bandWarnings = report.warnings.any(
      (issue) => issue.bandIndex != null,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PtSurface(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings(PlatformAdminKeys.sectionItemMeasurementBands),
                      style: type.panelTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings(PlatformAdminKeys.helpStepMeasurements),
                      style: type.meta,
                    ),
                  ],
                ),
              ),
              if (widget.editable && isDesktop) ...[
                const SizedBox(width: 12),
                PtButton(
                  key: const Key('measurement-bands-add'),
                  label: strings(PlatformAdminKeys.buttonMeasureBandAdd),
                  variant: PtButtonVariant.tonal,
                  onPressed: addBand,
                ),
              ],
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          PtBanner(
            key: const Key('measurement-bands-error'),
            tone: PtTone.danger,
            message: _error!,
          ),
        ],
        if (bandErrors) ...[
          const SizedBox(height: 16),
          PtBanner(
            key: const Key('measurement-bands-errors'),
            tone: PtTone.danger,
            message: strings(
              PlatformAdminKeys.healthCheckMeasurementBandsDescription,
            ),
          ),
        ],
        if (!bandErrors && bandWarnings) ...[
          const SizedBox(height: 16),
          PtBanner(
            key: const Key('measurement-bands-warnings'),
            tone: PtTone.warning,
            message: strings(
              PlatformAdminKeys.healthCheckMeasurementBandsDescription,
            ),
          ),
        ],
        if (listLevel.isNotEmpty) ...[
          const SizedBox(height: 8),
          BandIssueList(
            key: const Key('measurement-bands-field-issues'),
            strings: strings,
            issues: listLevel,
            fieldLabelFor: (code) =>
                _fieldLabelFor(strings, code, languageCode),
          ),
        ],
        const SizedBox(height: 16),
        if (_bands.isEmpty)
          PtEmpty(
            key: const Key('measurement-bands-empty'),
            icon: Icons.straighten_rounded,
            title: strings(PlatformAdminKeys.sectionItemMeasurementBands),
            message: strings(PlatformAdminKeys.helpStepMeasurements),
            action: widget.editable && isDesktop
                ? PtButton(
                    label: strings(PlatformAdminKeys.buttonMeasureBandAdd),
                    variant: PtButtonVariant.tonal,
                    onPressed: addBand,
                  )
                : null,
          )
        else
          PtSurface(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _bands.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _buildBandRow(
                    context,
                    strings,
                    type,
                    i,
                    _bands[i],
                    languageCode: languageCode,
                    directionRecords: directionRecords,
                    resultRecords: resultRecords,
                    issues: report.forBand(i),
                  ),
                ],
              ],
            ),
          ),
        if (widget.editable) ...[
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: PtButton(
              key: const Key('measurement-bands-save'),
              label: strings(CommonKeys.buttonSave),
              variant: PtButtonVariant.tonal,
              busy: _saving,
              onPressed: _saving || report.hasErrors ? null : save,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBandRow(
    BuildContext context,
    UiStrings strings,
    PtType type,
    int index,
    MeasurementBand band, {
    required String languageCode,
    required Iterable<ReferenceRecord>? directionRecords,
    required Iterable<ReferenceRecord>? resultRecords,
    List<MeasurementBandIssue> issues = const <MeasurementBandIssue>[],
  }) {
    final matchingField = widget.issueFields
        .where((f) => f.fieldCode == band.fieldCode)
        .firstOrNull;
    final fieldTitle =
        matchingField != null &&
            matchingField.labelFor(languageCode).trim().isNotEmpty
        ? matchingField.labelFor(languageCode).trim()
        : (band.fieldCode == 'MEASUREMENT'
              ? strings(PlatformAdminKeys.stepItemMeasurements)
              : referenceCodeLabel(strings, null, band.fieldCode));
    final derivedLabel = deriveBandLabel(
      direction: band.direction,
      minValue: band.minValue,
      maxValue: band.maxValue,
      unitCode: band.unitCode,
    );
    final dirLabel = referenceCodeLabel(
      strings,
      directionRecords,
      band.direction,
    );
    final resultLabel = referenceCodeLabel(
      strings,
      resultRecords,
      band.resultCode,
    );
    final resultTone = _toneForResult(resultRecords, band.resultCode);

    return Padding(
      key: Key('band-row-$index'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                    Text(fieldTitle, style: type.cardTitle),
                    const SizedBox(height: 2),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        band.fieldCode,
                        style: type.micro.copyWith(color: PtPalette.muted),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.editable)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PtIconButton(
                      key: Key('band-up-$index'),
                      icon: Icons.arrow_upward_rounded,
                      semanticLabel: strings(CommonKeys.buttonPrevious),
                      onPressed: index > 0 ? () => _moveBand(index, -1) : null,
                    ),
                    PtIconButton(
                      key: Key('band-down-$index'),
                      icon: Icons.arrow_downward_rounded,
                      semanticLabel: strings(CommonKeys.buttonNext),
                      onPressed: index < _bands.length - 1
                          ? () => _moveBand(index, 1)
                          : null,
                    ),
                    PtIconButton(
                      key: Key('band-edit-$index'),
                      icon: Icons.edit_outlined,
                      semanticLabel: strings(CommonKeys.buttonEdit),
                      onPressed: () => _editBand(index),
                    ),
                    PtIconButton(
                      key: Key('band-remove-$index'),
                      icon: Icons.delete_outline_rounded,
                      semanticLabel: strings(CommonKeys.buttonDelete),
                      onPressed: () => _removeBand(index),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: PtPill(
                  key: Key('band-label-$index'),
                  label: derivedLabel,
                  tone: PtTone.info,
                  showDot: false,
                ),
              ),
              PtPill(label: dirLabel, showDot: false),
              PtPill(label: resultLabel, tone: resultTone),
            ],
          ),
          if (issues.isNotEmpty)
            BandIssueList(
              key: Key('band-issues-$index'),
              strings: strings,
              issues: issues,
              fieldLabelFor: (code) =>
                  _fieldLabelFor(strings, code, languageCode),
            ),
        ],
      ),
    );
  }

  PtTone _toneForResult(Iterable<ReferenceRecord>? records, String code) {
    final record = records?.where((r) => r.code == code).firstOrNull;
    return switch (record?.tone) {
      'success' => PtTone.success,
      'warning' => PtTone.warning,
      'danger' => PtTone.danger,
      'info' => PtTone.info,
      _ => PtTone.neutral,
    };
  }
}

class _MeasurementBandEditorSheet extends ConsumerStatefulWidget {
  const _MeasurementBandEditorSheet({
    required this.initial,
    required this.numericFields,
    required this.otherBands,
    required this.directionRecords,
    required this.resultRecords,
    required this.units,
    required this.defaultUnit,
  });

  final MeasurementBand? initial;
  final List<IssueField> numericFields;
  final List<MeasurementBand> otherBands;
  final List<ReferenceRecord> directionRecords;
  final List<ReferenceRecord> resultRecords;
  final List<OptionValue> units;
  final String defaultUnit;

  @override
  ConsumerState<_MeasurementBandEditorSheet> createState() =>
      _MeasurementBandEditorSheetState();
}

class _MeasurementBandEditorSheetState
    extends ConsumerState<_MeasurementBandEditorSheet> {
  late String _fieldCode;
  late String _direction;
  late String _unitCode;
  late String _resultCode;
  late final TextEditingController _minController;
  late final TextEditingController _maxController;

  final _unitFocus = FocusNode();
  final _minFocus = FocusNode();
  final _maxFocus = FocusNode();

  String? _unitError;
  String? _minError;
  String? _maxError;
  String? _overlapError;
  String? _precisionError;

  int get _allowedDecimals =>
      allowedBandDecimals(_fieldCode, widget.numericFields);

  List<String> get _selectableDirections => widget.directionRecords
      .map((r) => r.code)
      .where((c) => c.isNotEmpty)
      .toList(growable: false);

  List<String> get _selectableResults => widget.resultRecords
      .where((r) => r.selectable)
      .map((r) => r.code)
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    final directions = _selectableDirections;
    final results = _selectableResults;

    _fieldCode = initial?.fieldCode.trim().isNotEmpty == true
        ? initial!.fieldCode.trim()
        : 'MEASUREMENT';
    _direction = initial != null && initial.direction.isNotEmpty
        ? initial.direction
        : (directions.isNotEmpty ? directions.first : '');
    _resultCode = initial != null && initial.resultCode.isNotEmpty
        ? initial.resultCode
        : (results.isNotEmpty ? results.first : '');
    _unitCode = _resolveInitialUnit(initial?.unitCode ?? '');
    _minController = TextEditingController(
      text: initial == null ? '0' : formatBandNumber(initial.minValue),
    );
    _maxController = TextEditingController(
      text: initial == null ? '0' : formatBandNumber(initial.maxValue),
    );
  }

  String _resolveInitialUnit(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isNotEmpty) {
      final match = matchMeasurementUnit(trimmed, widget.units);
      return match != null ? storedMeasurementUnitValue(match) : trimmed;
    }
    final fallback = widget.defaultUnit.trim();
    if (fallback.isNotEmpty) {
      final match = matchMeasurementUnit(fallback, widget.units);
      if (match != null) return storedMeasurementUnitValue(match);
      return fallback;
    }
    if (widget.units.isNotEmpty) {
      return storedMeasurementUnitValue(widget.units.first);
    }
    return '';
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    _unitFocus.dispose();
    _minFocus.dispose();
    _maxFocus.dispose();
    super.dispose();
  }

  String get _liveLabel {
    final minVal = double.tryParse(_minController.text.trim()) ?? 0;
    final maxVal = double.tryParse(_maxController.text.trim()) ?? 0;
    return deriveBandLabel(
      direction: _direction,
      minValue: minVal,
      maxValue: maxVal,
      unitCode: _unitCode,
    );
  }

  void _submit(UiStrings strings) {
    final unit = _unitCode.trim();
    final minVal = double.tryParse(_minController.text.trim());
    final maxVal = double.tryParse(_maxController.text.trim());

    String? unitErr;
    String? minErr;
    String? maxErr;
    String? overlapErr;
    String? precisionErr;

    if (unit.isEmpty) {
      unitErr = strings(CommonKeys.validationRequired);
    }
    if (minVal == null) {
      minErr = strings(CommonKeys.validationRequired);
    }
    if (maxVal == null) {
      maxErr = strings(CommonKeys.validationRequired);
    }
    if (minVal != null && maxVal != null && minVal >= maxVal) {
      minErr ??= strings(CommonKeys.validationRequired);
    }
    if (minVal != null && maxVal != null) {
      final scale = math.max(
        bandDecimalScale(minVal),
        bandDecimalScale(maxVal),
      );
      if (scale > _allowedDecimals) {
        precisionErr =
            '${strings(PlatformAdminKeys.fieldIssueDecimalPlaces)}: '
            '$_allowedDecimals ($scale)';
      }
    }
    if (unitErr == null && minErr == null && maxErr == null) {
      final hasOverlap = widget.otherBands.any(
        (other) =>
            other.fieldCode == _fieldCode &&
            other.unitCode.trim() == unit &&
            other.direction == _direction &&
            bandsOverlap(minVal!, maxVal!, other.minValue, other.maxValue),
      );
      if (hasOverlap) {
        overlapErr = strings(
          PlatformAdminKeys.healthCheckMeasurementBandsDescription,
        );
      }
    }

    setState(() {
      _unitError = unitErr;
      _minError = minErr;
      _maxError = maxErr;
      _overlapError = overlapErr;
      _precisionError = precisionErr;
    });

    if (unitErr != null) {
      _unitFocus.requestFocus();
      return;
    }
    if (minErr != null || overlapErr != null || precisionErr != null) {
      _minFocus.requestFocus();
      return;
    }
    if (maxErr != null) {
      _maxFocus.requestFocus();
      return;
    }

    Navigator.of(context).pop(
      MeasurementBand(
        fieldCode: _fieldCode,
        unitCode: unit,
        direction: _direction,
        minValue: minVal!,
        maxValue: maxVal!,
        resultCode: _resultCode,
        sortOrder: widget.initial?.sortOrder ?? 0,
        label: deriveBandLabel(
          direction: _direction,
          minValue: minVal,
          maxValue: maxVal,
          unitCode: unit,
        ),
      ),
    );
  }

  InputDecoration _dropdownDecoration({required bool hasError}) =>
      InputDecoration(
        filled: true,
        fillColor: PtPalette.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: hasError ? PtPalette.danger : PtPalette.border,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: hasError ? PtPalette.danger : PtPalette.border,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: hasError ? PtPalette.danger : PtPalette.accent,
            width: 1.5,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final languageCode = Localizations.localeOf(context).languageCode;
    final directions = _selectableDirections;
    final results = _selectableResults;

    final fieldOptions = <({String code, String label})>[
      (
        code: 'MEASUREMENT',
        label: strings(PlatformAdminKeys.stepItemMeasurements),
      ),
      for (final f in widget.numericFields)
        (
          code: f.fieldCode,
          label: f.labelFor(languageCode).trim().isNotEmpty
              ? f.labelFor(languageCode).trim()
              : f.fieldCode,
        ),
    ];

    final unitItems = <DropdownMenuItem<String>>[
      if (_unitCode.isNotEmpty &&
          !widget.units.any((u) => storedMeasurementUnitValue(u) == _unitCode))
        DropdownMenuItem<String>(
          value: _unitCode,
          child: Text(_unitCode, overflow: TextOverflow.ellipsis),
        ),
      for (final u in widget.units)
        DropdownMenuItem<String>(
          value: storedMeasurementUnitValue(u),
          child: Text(
            u.labelFor(languageCode).isNotEmpty
                ? u.labelFor(languageCode)
                : storedMeasurementUnitValue(u),
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];

    return PtSheet(
      key: const Key('band-editor-sheet'),
      title: widget.initial == null
          ? strings(PlatformAdminKeys.buttonMeasureBandAdd)
          : strings(CommonKeys.buttonEdit),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_overlapError != null) ...[
                      PtBanner(
                        key: const Key('band-editor-overlap-error'),
                        tone: PtTone.danger,
                        message: _overlapError!,
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      strings(PlatformAdminKeys.fieldIssueCode),
                      style: type.meta.copyWith(color: PtPalette.ink),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      key: const Key('band-field'),
                      initialValue:
                          fieldOptions.any((f) => f.code == _fieldCode)
                          ? _fieldCode
                          : fieldOptions.first.code,
                      isExpanded: true,
                      style: type.body,
                      decoration: _dropdownDecoration(hasError: false),
                      items: [
                        for (final opt in fieldOptions)
                          DropdownMenuItem<String>(
                            value: opt.code,
                            child: Text(opt.label),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _fieldCode = v;
                            _overlapError = null;
                            _precisionError = null;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      strings(PlatformAdminKeys.fieldMeasureDirection),
                      style: type.meta.copyWith(color: PtPalette.ink),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      key: const Key('band-direction'),
                      initialValue: directions.contains(_direction)
                          ? _direction
                          : (directions.isEmpty ? null : directions.first),
                      isExpanded: true,
                      style: type.body,
                      decoration: _dropdownDecoration(hasError: false),
                      items: [
                        for (final code in directions)
                          DropdownMenuItem<String>(
                            value: code,
                            child: Text(
                              referenceCodeLabel(
                                strings,
                                widget.directionRecords,
                                code,
                              ),
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _direction = v;
                            _overlapError = null;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: PtField(
                            key: const Key('band-min'),
                            label: strings(PlatformAdminKeys.fieldMeasureMin),
                            controller: _minController,
                            focusNode: _minFocus,
                            errorText: _minError,
                            onChanged: (_) => setState(() {
                              _minError = null;
                              _overlapError = null;
                              _precisionError = null;
                            }),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: PtField(
                            key: const Key('band-max'),
                            label: strings(PlatformAdminKeys.fieldMeasureMax),
                            controller: _maxController,
                            focusNode: _maxFocus,
                            errorText: _maxError,
                            onChanged: (_) => setState(() {
                              _maxError = null;
                              _overlapError = null;
                              _precisionError = null;
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _precisionError ??
                          '${strings(PlatformAdminKeys.fieldIssueDecimalPlaces)}: '
                              '$_allowedDecimals',
                      key: const Key('band-precision'),
                      style: type.micro.copyWith(
                        color: _precisionError != null
                            ? PtPalette.danger
                            : PtPalette.muted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${strings(PlatformAdminKeys.fieldItemMeasurementUnit)} *',
                      style: type.meta.copyWith(color: PtPalette.ink),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      key: const Key('band-unit'),
                      focusNode: _unitFocus,
                      initialValue: unitItems.any((i) => i.value == _unitCode)
                          ? _unitCode
                          : null,
                      isExpanded: true,
                      style: type.body,
                      decoration: _dropdownDecoration(
                        hasError: _unitError != null,
                      ),
                      items: unitItems,
                      onChanged: (v) => setState(() {
                        _unitCode = v ?? '';
                        _unitError = null;
                      }),
                    ),
                    if (_unitError != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _unitError!,
                        style: type.micro.copyWith(color: PtPalette.danger),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      strings(CommonKeys.tableStatus),
                      style: type.meta.copyWith(color: PtPalette.ink),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      key: const Key('band-result'),
                      initialValue: results.contains(_resultCode)
                          ? _resultCode
                          : (results.isEmpty ? null : results.first),
                      isExpanded: true,
                      style: type.body,
                      decoration: _dropdownDecoration(hasError: false),
                      items: [
                        for (final code in results)
                          DropdownMenuItem<String>(
                            value: code,
                            child: Text(
                              referenceCodeLabel(
                                strings,
                                widget.resultRecords,
                                code,
                              ),
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _resultCode = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          strings(PlatformAdminKeys.fieldItemStandardSpecEn),
                          style: type.meta.copyWith(color: PtPalette.muted),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: PtPill(
                            key: const Key('band-derived-label'),
                            label: _liveLabel,
                            tone: PtTone.info,
                            showDot: false,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                PtButton(
                  key: const Key('band-editor-save'),
                  label: strings(CommonKeys.buttonSave),
                  onPressed: () => _submit(strings),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
