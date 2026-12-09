import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../components/platform_buttons.dart';
import '../../components/platform_chips.dart';
import '../../components/platform_form.dart';
import '../../components/platform_shell.dart';
import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../platform_theme.dart';
import '../../reference_status_lookup.dart';
import 'option_label.dart';

import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

/// Codes for a served enum, in served order.
///
/// `selectable` is the backend's "this code may be chosen" flag: the result
/// taxonomy serves report-only codes next to the assessment results, and only
/// selectable values belong in an editor picker. A stored code is never
/// filtered out by this helper; callers keep it visible through
/// [pickerValue].
List<String> _selectableCodes(Iterable<ReferenceRecord>? records) => <String>[
  for (final record in records ?? const <ReferenceRecord>[])
    if (record.selectable) record.code,
];

/// The value a picker shows.
///
/// A stored code always wins, even after it stops being selectable (an
/// existing rule keeps its stored `resultCode`); only an empty stored value
/// falls back to the first served code, never to a local list.
String _pickerValue(String stored, List<String> served) {
  if (stored.isNotEmpty) return stored;
  return served.isEmpty ? '' : served.first;
}

/// Picker items for [codes], plus [current] when the stored code is no longer
/// in the served set, so a legacy value stays visible instead of being
/// silently rewritten on open.
List<DropdownMenuItem<String>> _codeItems({
  required UiStrings strings,
  required Iterable<ReferenceRecord>? records,
  required List<String> codes,
  required String current,
}) {
  final values = <String>[...codes];
  if (current.isNotEmpty && !values.contains(current)) values.add(current);
  return <DropdownMenuItem<String>>[
    for (final code in values)
      DropdownMenuItem<String>(
        value: code,
        child: Text(referenceCodeLabel(strings, records, code)),
      ),
  ];
}

/// Selectable result codes plus any stored requirement whose code is no longer
/// selectable, so an existing rule stays visible instead of silently
/// disappearing from the editor.
List<String> _requiredStatusChoices(
  List<String> selectable,
  Set<String> stored,
) {
  final codes = <String>[...selectable];
  for (final code in stored) {
    if (code.isNotEmpty && !codes.contains(code)) codes.add(code);
  }
  return codes;
}

String _resultLabel(
  UiStrings strings,
  Iterable<ReferenceRecord>? records,
  String code,
) => referenceCodeLabel(strings, records, code);


class LegacyIssueFieldsSection extends ConsumerStatefulWidget {
  const LegacyIssueFieldsSection({
    super.key,
    required this.fields,
    required this.optionSets,
    required this.editable,
    required this.onSave,
  });

  final List<IssueField> fields;
  final List<OptionSet> optionSets;
  final bool editable;
  final Future<void> Function(List<IssueField> fields) onSave;

  @override
  ConsumerState<LegacyIssueFieldsSection> createState() =>
      LegacyIssueFieldsSectionState();
}

class LegacyIssueFieldsSectionState
    extends ConsumerState<LegacyIssueFieldsSection> {
  Future<void> save() => _save();
  late List<_IssueFieldForm> _forms;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _forms = widget.fields.map(_IssueFieldForm.new).toList();
  }

  @override
  void didUpdateWidget(covariant LegacyIssueFieldsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.fields, widget.fields)) {
      _disposeForms();
      _forms = widget.fields.map(_IssueFieldForm.new).toList();
    }
  }

  void _disposeForms() {
    for (final form in _forms) {
      form.dispose();
    }
  }

  @override
  void dispose() {
    _disposeForms();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final inputTypes = _selectableCodes(
      ref.read(enumsProvider(inputTypeEnum)).value,
    );
    final fallbackInputType = inputTypes.isEmpty ? '' : inputTypes.first;
    try {
      await widget.onSave([
        for (var index = 0; index < _forms.length; index++)
          _forms[index].toIssueField(
            index,
            fallbackInputType: fallbackInputType,
          ),
      ]);
    } catch (error) {
      if (!mounted) return;
      _showSnack(context, _failureMessage(error), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final inputTypeRecords = ref.watch(enumsProvider(inputTypeEnum)).value;
    final inputTypes = _selectableCodes(inputTypeRecords);
    final resultRecords = ref.watch(enumsProvider('result')).value;
    final selectableResults = _selectableCodes(resultRecords);
    return PlatformSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlatformSectionHeader(
            title: strings(PlatformAdminKeys.sectionItemIssueFields),
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < _forms.length; index++) ...[
            _buildFieldRow(
              strings,
              index,
              inputTypeRecords: inputTypeRecords,
              inputTypes: inputTypes,
              resultRecords: resultRecords,
              selectableResults: selectableResults,
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            runSpacing: 10,
            children: [
              PlatformSecondaryButton(
                label: strings(PlatformAdminKeys.buttonItemAdd),
                icon: Icons.add_rounded,
                onPressed: widget.editable && inputTypes.isNotEmpty
                    ? () => setState(
                        () => _forms.add(
                          _IssueFieldForm.empty(
                            _forms.length,
                            fallbackInputType: inputTypes.isEmpty
                                ? ''
                                : inputTypes.first,
                          ),
                        ),
                      )
                    : null,
              ),
              PlatformPrimaryButton(
                label: strings(CommonKeys.buttonSave),
                isLoading: _saving,
                onPressed: widget.editable && !_saving ? _save : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFieldRow(
    dynamic strings,
    int index, {
    required Iterable<ReferenceRecord>? inputTypeRecords,
    required List<String> inputTypes,
    required Iterable<ReferenceRecord>? resultRecords,
    required List<String> selectableResults,
  }) {
    final form = _forms[index];
    final optionCodes = widget.optionSets
        .map((optionSet) => optionSet.code)
        .toSet();
    OptionSet? selectedOptionSet;
    for (final optionSet in widget.optionSets) {
      if (optionSet.code == form.optionSetCode) {
        selectedOptionSet = optionSet;
        break;
      }
    }
    final usesOptions =
        form.inputType == 'SELECT' || form.inputType == 'MULTI_SELECT';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PtTheme.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PtTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: PlatformTextField(
                  controller: form.fieldCode,
                  label: strings(PlatformAdminKeys.fieldIssueCode),
                  enabled: widget.editable,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: strings(CommonKeys.buttonDelete),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: PtTheme.rose,
                ),
                onPressed: widget.editable
                    ? () => setState(() {
                        form.dispose();
                        _forms.removeAt(index);
                      })
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final fieldWidth = constraints.maxWidth >= 700
                  ? (constraints.maxWidth - 16) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 12,
                children: [
                  for (final field in <Widget>[
                    PlatformTextField(
                      key: const Key('issue-field-label'),
                      controller: form.label,
                      label: strings(PlatformAdminKeys.fieldItemLabelEn),
                      enabled: widget.editable,
                    ),
                    IgnorePointer(
                      ignoring: !widget.editable,
                      child: Opacity(
                        opacity: widget.editable ? 1 : 0.6,
                        child: PlatformDropdown<String>(
                          key: Key('issue-field-input-type-$index'),
                          label: strings(
                            PlatformAdminKeys.fieldIssueInputType,
                          ),
                          value: _pickerValue(form.inputType, inputTypes),
                          items: _codeItems(
                            strings: strings,
                            records: inputTypeRecords,
                            codes: inputTypes,
                            current: _pickerValue(form.inputType, inputTypes),
                          ),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => form.inputType = value);
                            }
                          },
                        ),
                      ),
                    ),
                    IgnorePointer(
                      ignoring: !widget.editable,
                      child: Opacity(
                        opacity: widget.editable ? 1 : 0.6,
                        child: PlatformDropdown<String>(
                          label: strings(
                            PlatformAdminKeys.fieldIssueOptionSet,
                          ),
                          value: form.optionSetCode,
                          items: [
                            const DropdownMenuItem(value: '', child: Text('Ã¢â‚¬â€')),
                            for (final optionSet in widget.optionSets)
                              DropdownMenuItem(
                                value: optionSet.code,
                                child: Text(_optionSetName(optionSet)),
                              ),
                            if (form.optionSetCode.isNotEmpty &&
                                !optionCodes.contains(form.optionSetCode))
                              DropdownMenuItem(
                                value: form.optionSetCode,
                                child: Text(form.optionSetCode),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => form.optionSetCode = value);
                            }
                          },
                        ),
                      ),
                    ),
                    PlatformTextField(
                      controller: form.minValue,
                      label: strings(PlatformAdminKeys.fieldMeasureMin),
                      enabled: widget.editable,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                    PlatformTextField(
                      controller: form.maxValue,
                      label: strings(PlatformAdminKeys.fieldMeasureMax),
                      enabled: widget.editable,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                    PlatformTextField(
                      controller: form.decimalPlaces,
                      label: strings(
                        PlatformAdminKeys.fieldIssueDecimalPlaces,
                      ),
                      enabled: widget.editable,
                      keyboardType: TextInputType.number,
                    ),
                    PlatformTextField(
                      controller: form.dependsOnFieldCode,
                      label: strings(
                        PlatformAdminKeys.fieldIssueDependsOn,
                      ),
                      enabled: widget.editable,
                    ),
                    PlatformTextField(
                      controller: form.dependsOnValueCode,
                      label: strings(
                        PlatformAdminKeys.fieldIssueDependsOnValue,
                      ),
                      enabled: widget.editable,
                    ),
                    PlatformTextField(
                      controller: form.sortOrder,
                      label: strings(PlatformAdminKeys.fieldCategoryOrder),
                      enabled: widget.editable,
                      keyboardType: TextInputType.number,
                    ),
                  ])
                    SizedBox(width: fieldWidth, child: field),
                ],
              );
            },
          ),
          if (usesOptions &&
              selectedOptionSet != null &&
              selectedOptionSet.values.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              strings(PlatformAdminKeys.fieldIssueAllowedValues),
              style: PtTheme.font(
                12,
                weight: FontWeight.w700,
                color: PtTheme.ink,
              ),
            ),
            const SizedBox(height: 6),
            IgnorePointer(
              ignoring: !widget.editable,
              child: Opacity(
                opacity: widget.editable ? 1 : 0.6,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final value in selectedOptionSet.values)
                      PlatformFilterChip(
                        label: optionValueLabel(UiStrings.of(context), value),
                        selected: form.allowedValues.contains(value.code),
                        onTap: () => setState(() {
                          if (form.allowedValues.contains(value.code)) {
                            form.allowedValues.remove(value.code);
                          } else {
                            form.allowedValues.add(value.code);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _SwitchTile(
                label: strings(CommonKeys.validationRequired),
                value: form.required,
                enabled: widget.editable,
                onChanged: (value) => setState(() => form.required = value),
              ),
              _SwitchTile(
                label: strings(PlatformAdminKeys.fieldIssueAllowMultiple),
                value: form.allowMultiple,
                enabled: widget.editable,
                onChanged: (value) =>
                    setState(() => form.allowMultiple = value),
              ),
              _SwitchTile(
                label: strings(PlatformAdminKeys.fieldItemAllowFreeText),
                value: form.allowFreeText,
                enabled: widget.editable,
                onChanged: (value) =>
                    setState(() => form.allowFreeText = value),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            strings(PlatformAdminKeys.fieldIssueRequiredForStatuses),
            style: PtTheme.font(
              12,
              weight: FontWeight.w700,
              color: PtTheme.ink,
            ),
          ),
          const SizedBox(height: 6),
          IgnorePointer(
            ignoring: !widget.editable,
            child: Opacity(
              opacity: widget.editable ? 1 : 0.6,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final status in _requiredStatusChoices(
                    selectableResults,
                    form.requiredForStatuses,
                  ))
                    PlatformFilterChip(
                      label: _resultLabel(strings, resultRecords, status),
                      selected: form.requiredForStatuses.contains(status),
                      onTap: () => setState(() {
                        if (form.requiredForStatuses.contains(status)) {
                          form.requiredForStatuses.remove(status);
                        } else {
                          form.requiredForStatuses.add(status);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IssueFieldForm {
  _IssueFieldForm(IssueField field)
    : initialId = field.id,
      fieldCode = TextEditingController(text: field.fieldCode),
      label = TextEditingController(text: field.label),
      inputType = field.inputType,
      optionSetCode = field.optionSetCode,
      unitSetCode = field.unitSetCode,
      required = field.required,
      requiredForStatuses = field.requiredForStatuses.toSet(),
      minValue = TextEditingController(text: field.minValue?.toString() ?? ''),
      maxValue = TextEditingController(text: field.maxValue?.toString() ?? ''),
      decimalPlaces = TextEditingController(
        text: field.decimalPlaces.toString(),
      ),
      dependsOnFieldCode = TextEditingController(
        text: field.dependsOnFieldCode,
      ),
      dependsOnValueCode = TextEditingController(
        text: field.dependsOnValueCode,
      ),
      allowMultiple = field.allowMultiple,
      allowFreeText = field.allowFreeText,
      sortOrder = TextEditingController(text: field.sortOrder.toString()),
      allowedValues = List<String>.from(field.allowedValues);

  _IssueFieldForm.empty(int index, {String fallbackInputType = ''})
    : initialId = null,
      fieldCode = TextEditingController(),
      label = TextEditingController(),
      inputType = fallbackInputType,
      optionSetCode = '',
      unitSetCode = '',
      required = false,
      requiredForStatuses = <String>{},
      minValue = TextEditingController(),
      maxValue = TextEditingController(),
      decimalPlaces = TextEditingController(text: '0'),
      dependsOnFieldCode = TextEditingController(),
      dependsOnValueCode = TextEditingController(),
      allowMultiple = false,
      allowFreeText = false,
      sortOrder = TextEditingController(text: index.toString()),
      allowedValues = const <String>[];

  final String? initialId;
  final TextEditingController fieldCode;
  final TextEditingController label;
  String inputType;
  String optionSetCode;
  String unitSetCode;
  bool required;
  final Set<String> requiredForStatuses;
  final TextEditingController minValue;
  final TextEditingController maxValue;
  final TextEditingController decimalPlaces;
  final TextEditingController dependsOnFieldCode;
  final TextEditingController dependsOnValueCode;
  bool allowMultiple;
  bool allowFreeText;
  final TextEditingController sortOrder;
  final List<String> allowedValues;

  IssueField toIssueField(int index, {String fallbackInputType = ''}) =>
      IssueField(
        id: initialId,
        fieldCode: fieldCode.text.trim(),
        label: label.text.trim(),
        inputType: inputType.isEmpty ? fallbackInputType : inputType,
        optionSetCode: optionSetCode,
        unitSetCode: unitSetCode,
        required: required,
        requiredForStatuses: requiredForStatuses.toList(),
        minValue: double.tryParse(minValue.text.trim()),
        maxValue: double.tryParse(maxValue.text.trim()),
        decimalPlaces: int.tryParse(decimalPlaces.text.trim()) ?? 0,
        dependsOnFieldCode: dependsOnFieldCode.text.trim(),
        dependsOnValueCode: dependsOnValueCode.text.trim(),
        allowMultiple: allowMultiple,
        allowFreeText: allowFreeText,
        sortOrder: int.tryParse(sortOrder.text.trim()) ?? index,
        allowedValues: allowedValues,
      );

  void dispose() {
    fieldCode.dispose();
    label.dispose();
    minValue.dispose();
    maxValue.dispose();
    decimalPlaces.dispose();
    dependsOnFieldCode.dispose();
    dependsOnValueCode.dispose();
    sortOrder.dispose();
  }
}

class LegacyMeasurementBandsSection extends ConsumerStatefulWidget {
  const LegacyMeasurementBandsSection({
    super.key,
    required this.bands,
    required this.editable,
    required this.onSave,
  });

  final List<MeasurementBand> bands;
  final bool editable;
  final Future<void> Function(List<MeasurementBand> bands) onSave;

  @override
  ConsumerState<LegacyMeasurementBandsSection> createState() =>
      LegacyMeasurementBandsSectionState();
}

class LegacyMeasurementBandsSectionState
    extends ConsumerState<LegacyMeasurementBandsSection> {
  Future<void> save() => _save();
  late List<_MeasurementBandForm> _forms;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _forms = widget.bands.map(_MeasurementBandForm.new).toList();
  }

  @override
  void didUpdateWidget(covariant LegacyMeasurementBandsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.bands, widget.bands)) {
      _disposeForms();
      _forms = widget.bands.map(_MeasurementBandForm.new).toList();
    }
  }

  void _disposeForms() {
    for (final form in _forms) {
      form.dispose();
    }
  }

  @override
  void dispose() {
    _disposeForms();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final directions = _selectableCodes(
      ref.read(enumsProvider(measurementDirectionEnum)).value,
    );
    final results = _selectableCodes(ref.read(enumsProvider('result')).value);
    try {
      await widget.onSave([
        for (final form in _forms)
          form.toBand(
            fallbackDirection: directions.isEmpty ? '' : directions.first,
            fallbackResultCode: results.isEmpty ? '' : results.first,
          ),
      ]);
    } catch (error) {
      if (!mounted) return;
      _showSnack(context, _failureMessage(error), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final directionRecords = ref
        .watch(enumsProvider(measurementDirectionEnum))
        .value;
    final directions = _selectableCodes(directionRecords);
    final resultRecords = ref.watch(enumsProvider('result')).value;
    final selectableResults = _selectableCodes(resultRecords);
    return PlatformSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlatformSectionHeader(
            title: strings(PlatformAdminKeys.sectionItemMeasurementBands),
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < _forms.length; index++) ...[
            _buildBandRow(
              strings,
              index,
              directionRecords: directionRecords,
              directions: directions,
              resultRecords: resultRecords,
              selectableResults: selectableResults,
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            runSpacing: 10,
            children: [
              PlatformSecondaryButton(
                label: strings(PlatformAdminKeys.buttonItemAdd),
                icon: Icons.add_rounded,
                onPressed:
                    widget.editable &&
                        directions.isNotEmpty &&
                        selectableResults.isNotEmpty
                    ? () => setState(
                        () => _forms.add(
                          _MeasurementBandForm(
                            MeasurementBand(
                              fieldCode: '',
                              unitCode: '',
                              direction: directions.isEmpty
                                  ? ''
                                  : directions.first,
                              minValue: 0,
                              maxValue: 0,
                              resultCode: selectableResults.isEmpty
                                  ? ''
                                  : selectableResults.first,
                              sortOrder: _forms.length,
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
              PlatformPrimaryButton(
                label: strings(CommonKeys.buttonSave),
                isLoading: _saving,
                onPressed: widget.editable && !_saving ? _save : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBandRow(
    dynamic strings,
    int index, {
    required Iterable<ReferenceRecord>? directionRecords,
    required List<String> directions,
    required Iterable<ReferenceRecord>? resultRecords,
    required List<String> selectableResults,
  }) {
    final form = _forms[index];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PtTheme.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PtTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: PlatformTextField(
                  controller: form.fieldCode,
                  label: strings(PlatformAdminKeys.fieldIssueCode),
                  enabled: widget.editable,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: strings(CommonKeys.buttonDelete),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: PtTheme.rose,
                ),
                onPressed: widget.editable
                    ? () => setState(() {
                        form.dispose();
                        _forms.removeAt(index);
                      })
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final fieldWidth = constraints.maxWidth >= 700
                  ? (constraints.maxWidth - 16) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 12,
                children: [
                  for (final field in <Widget>[
                    PlatformTextField(
                      controller: form.unitCode,
                      label: strings(
                        PlatformAdminKeys.fieldItemMeasurementUnit,
                      ),
                      enabled: widget.editable,
                    ),
                    IgnorePointer(
                      ignoring: !widget.editable,
                      child: Opacity(
                        opacity: widget.editable ? 1 : 0.6,
                        child: PlatformDropdown<String>(
                          key: Key('band-direction-$index'),
                          label: strings(
                            PlatformAdminKeys.fieldMeasureDirection,
                          ),
                          value: _pickerValue(form.direction, directions),
                          items: _codeItems(
                            strings: strings,
                            records: directionRecords,
                            codes: directions,
                            current: _pickerValue(form.direction, directions),
                          ),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => form.direction = value);
                            }
                          },
                        ),
                      ),
                    ),
                    PlatformTextField(
                      controller: form.minValue,
                      label: strings(PlatformAdminKeys.fieldMeasureMin),
                      enabled: widget.editable,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                    PlatformTextField(
                      controller: form.maxValue,
                      label: strings(PlatformAdminKeys.fieldMeasureMax),
                      enabled: widget.editable,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                    IgnorePointer(
                      ignoring: !widget.editable,
                      child: Opacity(
                        opacity: widget.editable ? 1 : 0.6,
                        child: PlatformDropdown<String>(
                          key: Key('band-result-$index'),
                          label: strings(CommonKeys.tableStatus),
                          value: _pickerValue(
                            form.resultCode,
                            selectableResults,
                          ),
                          items: _codeItems(
                            strings: strings,
                            records: resultRecords,
                            codes: selectableResults,
                            current: _pickerValue(
                              form.resultCode,
                              selectableResults,
                            ),
                          ),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => form.resultCode = value);
                            }
                          },
                        ),
                      ),
                    ),
                    PlatformTextField(
                      key: const Key('band-label'),
                      controller: form.label,
                      label: strings(PlatformAdminKeys.fieldItemLabelEn),
                      enabled: widget.editable,
                    ),
                    PlatformTextField(
                      controller: form.sortOrder,
                      label: strings(PlatformAdminKeys.fieldCategoryOrder),
                      enabled: widget.editable,
                      keyboardType: TextInputType.number,
                    ),
                  ])
                    SizedBox(width: fieldWidth, child: field),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MeasurementBandForm {
  _MeasurementBandForm(MeasurementBand band)
    : fieldCode = TextEditingController(text: band.fieldCode),
      unitCode = TextEditingController(text: band.unitCode),
      direction = band.direction,
      minValue = TextEditingController(text: band.minValue.toString()),
      maxValue = TextEditingController(text: band.maxValue.toString()),
      resultCode = band.resultCode,
      label = TextEditingController(text: band.label),
      sortOrder = TextEditingController(text: band.sortOrder.toString());

  final TextEditingController fieldCode;
  final TextEditingController unitCode;
  String direction;
  final TextEditingController minValue;
  final TextEditingController maxValue;
  String resultCode;
  final TextEditingController label;
  final TextEditingController sortOrder;

  MeasurementBand toBand({
    String fallbackDirection = '',
    String fallbackResultCode = '',
  }) => MeasurementBand(
    fieldCode: fieldCode.text.trim(),
    unitCode: unitCode.text.trim(),
    direction: direction.isEmpty ? fallbackDirection : direction,
    minValue: double.tryParse(minValue.text.trim()) ?? 0,
    maxValue: double.tryParse(maxValue.text.trim()) ?? 0,
    resultCode: resultCode.isEmpty ? fallbackResultCode : resultCode,
    label: label.text.trim(),
    sortOrder: int.tryParse(sortOrder.text.trim()) ?? 0,
  );

  void dispose() {
    fieldCode.dispose();
    unitCode.dispose();
    minValue.dispose();
    maxValue.dispose();
    label.dispose();
    sortOrder.dispose();
  }
}

String _optionSetName(OptionSet set) {
  return set.name.isEmpty ? set.code : set.name;
}

String _failureMessage(Object error) {
  if (error is AppFailure) {
    return error.statusCode == null
        ? error.messageKey
        : '${error.messageKey} (${error.statusCode})';
  }
  return error.toString();
}

void _showSnack(BuildContext context, String message, {bool isError = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: isError ? PtTheme.rose : PtTheme.deepGreen,
      content: Text(
        message,
        style: PtTheme.font(13, lineHeight: 18, color: PtTheme.white),
      ),
      duration: const Duration(seconds: 3),
    ),
  );
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: PtTheme.canvas,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: PtTheme.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          activeThumbColor: PtTheme.deepGreen,
          title: Text(
            label,
            style: PtTheme.font(
              12,
              weight: FontWeight.w600,
              color: PtTheme.ink,
            ),
          ),
          value: value,
          onChanged: enabled ? onChanged : null,
        ),
      ),
    );
  }
}

