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
import 'master_item_error_messages.dart';

/// Auto-slugs an uppercase `A-Z0-9_` field code from an English [label].
String slugIssueFieldCode(String label) {
  final upper = label
      .trim()
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  if (upper.length <= 60) return upper;
  return upper.substring(0, 60).replaceAll(RegExp(r'_+$'), '');
}

/// Control Room rebuild of the Issue Fields step (`?step=fields`).
///
/// All values are catalog/enum selections; only the English field label is
/// authored copy. Free-text issue inputs are always disabled (`allowFreeText: false`).
class IssueFieldsSection extends ConsumerStatefulWidget {
  const IssueFieldsSection({
    super.key,
    required this.fields,
    required this.optionSets,
    required this.resultOptions,
    required this.editable,
    required this.onSave,
  });

  final List<IssueField> fields;
  final List<OptionSet> optionSets;
  final List<String> resultOptions;
  final bool editable;
  final Future<void> Function(List<IssueField> fields) onSave;

  @override
  ConsumerState<IssueFieldsSection> createState() => IssueFieldsSectionState();
}

class IssueFieldsSectionState extends ConsumerState<IssueFieldsSection> {
  late List<IssueField> _fields;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fields = List<IssueField>.from(widget.fields)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  @override
  void didUpdateWidget(covariant IssueFieldsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.fields, widget.fields)) {
      _fields = List<IssueField>.from(widget.fields)
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    }
  }

  Future<void> addField() async {
    if (!widget.editable) return;
    final edited = await _openEditor(initial: null, index: null);
    if (edited == null || !mounted) return;
    setState(() {
      _error = null;
      _fields.add(_withNormalizedValues(edited, _fields.length));
    });
  }

  Future<void> _editField(int index) async {
    if (!widget.editable) return;
    final edited = await _openEditor(initial: _fields[index], index: index);
    if (edited == null || !mounted) return;
    setState(() {
      _error = null;
      _fields[index] = _withNormalizedValues(edited, index);
    });
  }

  void _removeField(int index) {
    if (!widget.editable) return;
    setState(() {
      _error = null;
      _fields.removeAt(index);
    });
  }

  void _moveField(int index, int delta) {
    if (!widget.editable) return;
    final target = index + delta;
    if (target < 0 || target >= _fields.length) return;
    setState(() {
      final item = _fields.removeAt(index);
      _fields.insert(target, item);
    });
  }

  IssueField _withNormalizedValues(IssueField field, int sortOrder) {
    final usesOptions =
        field.inputType == 'SELECT' || field.inputType == 'MULTI_SELECT';
    final selectedSet = widget.optionSets
        .where((s) => s.code == field.optionSetCode)
        .firstOrNull;
    final derivedValues = usesOptions && selectedSet != null
        ? selectedSet.values
              .where((v) => v.status.trim().toUpperCase() == 'ACTIVE')
              .map((v) => v.code)
              .toList(growable: false)
        : const <String>[];

    return IssueField(
      id: field.id,
      fieldCode: field.fieldCode,
      fieldRole: field.fieldRole,
      label: field.label,
      translations: field.translations,
      inputType: field.inputType,
      optionSetCode: usesOptions ? field.optionSetCode : '',
      unitSetCode: field.inputType == 'NUMBER' ? field.unitSetCode : '',
      required: field.required,
      requiredForStatuses: field.requiredForStatuses,
      minValue: field.inputType == 'NUMBER' ? field.minValue : null,
      maxValue: field.inputType == 'NUMBER' ? field.maxValue : null,
      decimalPlaces: field.inputType == 'NUMBER' ? field.decimalPlaces : 0,
      dependsOnFieldCode: field.dependsOnFieldCode == field.fieldCode
          ? ''
          : field.dependsOnFieldCode,
      dependsOnValueCode: field.dependsOnFieldCode.isEmpty
          ? ''
          : field.dependsOnValueCode,
      allowMultiple: field.allowMultiple,
      allowFreeText: false,
      sortOrder: sortOrder,
      allowedValues: derivedValues,
    );
  }

  Future<IssueField?> _openEditor({
    required IssueField? initial,
    required int? index,
  }) {
    final existingCodes = <String>{
      for (var i = 0; i < _fields.length; i++)
        if (i != index) _fields[i].fieldCode.trim().toUpperCase(),
    };
    final otherFields = <IssueField>[
      for (var i = 0; i < _fields.length; i++)
        if (i != index) _fields[i],
    ];
    return showPtModal<IssueField>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _IssueFieldEditorSheet(
        initial: initial,
        existingCodes: existingCodes,
        otherFields: otherFields,
        optionSets: widget.optionSets,
        allOptionSets:
            ref.read(optionSetsProvider).asData?.value ?? widget.optionSets,
        resultOptions: widget.resultOptions,
      ),
    );
  }

  Future<void> save() async {
    if (_saving || !widget.editable) return;
    final strings = ref.read(uiStringsProvider);
    final payload = <IssueField>[
      for (var i = 0; i < _fields.length; i++)
        _withNormalizedValues(_fields[i], i),
    ];

    setState(() {
      _saving = true;
      _error = null;
    });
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
      setState(() => _error = itemCreateFailureMessage(strings, error));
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
    final inputTypeRecords = ref.watch(enumsProvider(inputTypeEnum)).value;
    final resultRecords = ref.watch(enumsProvider('result')).value;
    final allSets =
        ref.watch(optionSetsProvider).asData?.value ?? widget.optionSets;

    return Column(
      key: const Key('issue-fields-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PtSurface(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings(PlatformAdminKeys.sectionItemIssueFields),
                      style: type.panelTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings(PlatformAdminKeys.helpStepIssueOptions),
                      style: type.meta,
                    ),
                  ],
                ),
              ),
              if (widget.editable && isDesktop) ...[
                const SizedBox(width: 12),
                PtButton(
                  key: const Key('issue-fields-add'),
                  label: strings(PlatformAdminKeys.buttonItemAdd),
                  variant: PtButtonVariant.tonal,
                  onPressed: addField,
                ),
              ],
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          PtBanner(
            key: const Key('issue-fields-error'),
            tone: PtTone.danger,
            message: _error!,
          ),
        ],
        const SizedBox(height: 16),
        if (_fields.isEmpty)
          PtEmpty(
            key: const Key('issue-fields-empty'),
            icon: Icons.tune_rounded,
            title: strings(PlatformAdminKeys.sectionItemIssueFields),
            message: strings(PlatformAdminKeys.helpStepIssueOptions),
            action: widget.editable && isDesktop
                ? PtButton(
                    label: strings(PlatformAdminKeys.buttonItemAdd),
                    variant: PtButtonVariant.tonal,
                    onPressed: addField,
                  )
                : null,
          )
        else
          PtSurface(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _fields.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _buildFieldRow(
                    context,
                    strings,
                    type,
                    i,
                    _fields[i],
                    languageCode: languageCode,
                    inputTypeRecords: inputTypeRecords,
                    resultRecords: resultRecords,
                    allSets: allSets,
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
              key: const Key('issue-fields-save'),
              label: strings(CommonKeys.buttonSave),
              variant: PtButtonVariant.tonal,
              busy: _saving,
              onPressed: _saving ? null : save,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFieldRow(
    BuildContext context,
    UiStrings strings,
    PtType type,
    int index,
    IssueField field, {
    required String languageCode,
    required Iterable<ReferenceRecord>? inputTypeRecords,
    required Iterable<ReferenceRecord>? resultRecords,
    required List<OptionSet> allSets,
  }) {
    final localizedLabel = field.labelFor(languageCode).trim();
    final title = localizedLabel.isNotEmpty ? localizedLabel : field.fieldCode;
    final inputLabel = referenceCodeLabel(
      strings,
      inputTypeRecords,
      field.inputType,
    );
    final optionSet = allSets
        .where((s) => s.code == field.optionSetCode)
        .firstOrNull;
    final unitSet = allSets
        .where((s) => s.code == field.unitSetCode)
        .firstOrNull;
    final setLabel = field.optionSetCode.isNotEmpty
        ? (optionSet?.nameFor(languageCode).isNotEmpty == true
              ? optionSet!.nameFor(languageCode)
              : field.optionSetCode)
        : (field.unitSetCode.isNotEmpty
              ? (unitSet?.nameFor(languageCode).isNotEmpty == true
                    ? unitSet!.nameFor(languageCode)
                    : field.unitSetCode)
              : null);

    return Padding(
      key: Key('issue-field-row-${field.fieldCode}'),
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
                    Text(title, style: type.cardTitle),
                    const SizedBox(height: 2),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        field.fieldCode,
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
                      key: Key('issue-field-up-$index'),
                      icon: Icons.arrow_upward_rounded,
                      semanticLabel: strings(CommonKeys.buttonPrevious),
                      onPressed: index > 0 ? () => _moveField(index, -1) : null,
                    ),
                    PtIconButton(
                      key: Key('issue-field-down-$index'),
                      icon: Icons.arrow_downward_rounded,
                      semanticLabel: strings(CommonKeys.buttonNext),
                      onPressed: index < _fields.length - 1
                          ? () => _moveField(index, 1)
                          : null,
                    ),
                    PtIconButton(
                      key: Key('issue-field-edit-$index'),
                      icon: Icons.edit_outlined,
                      semanticLabel: strings(CommonKeys.buttonEdit),
                      onPressed: () => _editField(index),
                    ),
                    PtIconButton(
                      key: Key('issue-field-remove-$index'),
                      icon: Icons.delete_outline_rounded,
                      semanticLabel: strings(CommonKeys.buttonDelete),
                      onPressed: () => _removeField(index),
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
              PtPill(label: inputLabel, tone: PtTone.info, showDot: false),
              if (field.fieldRole.isNotEmpty)
                PtPill(
                  key: Key('issue-field-role-pill-${field.fieldCode}'),
                  label: field.fieldRole,
                  showDot: false,
                ),
              if (setLabel != null) PtPill(label: setLabel, showDot: false),
              if (field.inputType == 'NUMBER')
                PtPill(
                  key: Key('issue-field-decimals-pill-${field.fieldCode}'),
                  label:
                      '${strings(PlatformAdminKeys.fieldIssueDecimalPlaces)}: '
                      '${field.decimalPlaces}',
                  showDot: false,
                ),
              if (field.required)
                PtPill(
                  label: strings(CommonKeys.validationRequired),
                  tone: PtTone.warning,
                  showDot: false,
                ),
              for (final status in field.requiredForStatuses)
                PtPill(
                  label:
                      '${strings(CommonKeys.validationRequired)}: ${referenceCodeLabel(strings, resultRecords, status)}',
                  tone: PtTone.warning,
                  showDot: false,
                ),
            ],
          ),
          if (field.dependsOnFieldCode.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _dependencySummary(
                strings,
                field,
                languageCode: languageCode,
                allSets: allSets,
              ),
              style: type.meta,
            ),
          ],
        ],
      ),
    );
  }

  String _dependencySummary(
    UiStrings strings,
    IssueField field, {
    required String languageCode,
    required List<OptionSet> allSets,
  }) {
    final parent = _fields
        .where((f) => f.fieldCode == field.dependsOnFieldCode)
        .firstOrNull;
    final parentLabel =
        parent != null && parent.labelFor(languageCode).trim().isNotEmpty
        ? parent.labelFor(languageCode).trim()
        : referenceCodeLabel(strings, null, field.dependsOnFieldCode);

    var valueLabel = '';
    if (field.dependsOnValueCode.isNotEmpty) {
      if (parent != null && parent.optionSetCode.isNotEmpty) {
        final set = allSets
            .where((s) => s.code == parent.optionSetCode)
            .firstOrNull;
        final opt = set?.values
            .where((v) => v.code == field.dependsOnValueCode)
            .firstOrNull;
        if (opt != null) {
          final localized = opt.labelFor(languageCode).trim();
          valueLabel = localized.isNotEmpty
              ? localized
              : (opt.label.trim().isNotEmpty
                    ? opt.label.trim()
                    : referenceCodeLabel(strings, null, opt.code));
        }
      }
      if (valueLabel.isEmpty) {
        valueLabel = referenceCodeLabel(
          strings,
          null,
          field.dependsOnValueCode,
        );
      }
    }
    return '${strings(PlatformAdminKeys.fieldIssueDependsOn)}: $parentLabel${valueLabel.isNotEmpty ? ' = $valueLabel' : ''}';
  }
}

class _IssueFieldEditorSheet extends ConsumerStatefulWidget {
  const _IssueFieldEditorSheet({
    required this.initial,
    required this.existingCodes,
    required this.otherFields,
    required this.optionSets,
    required this.allOptionSets,
    required this.resultOptions,
  });

  final IssueField? initial;
  final Set<String> existingCodes;
  final List<IssueField> otherFields;
  final List<OptionSet> optionSets;
  final List<OptionSet> allOptionSets;
  final List<String> resultOptions;

  @override
  ConsumerState<_IssueFieldEditorSheet> createState() =>
      _IssueFieldEditorSheetState();
}

class _IssueFieldEditorSheetState
    extends ConsumerState<_IssueFieldEditorSheet> {
  late final TextEditingController _label;
  late final TextEditingController _minValue;
  late final TextEditingController _maxValue;
  late final TextEditingController _decimalPlaces;
  final _labelFocus = FocusNode();
  final _optionSetFocus = FocusNode();
  final _minFocus = FocusNode();
  final _maxFocus = FocusNode();
  final _decimalsFocus = FocusNode();

  late String _fieldCode;
  late String _inputType;
  late String _optionSetCode;
  late String _unitSetCode;
  late bool _required;
  late Set<String> _requiredForStatuses;
  late String _dependsOnFieldCode;
  late String _dependsOnValueCode;
  late bool _allowMultiple;

  String? _labelError;
  String? _optionSetError;
  String? _minError;
  String? _maxError;
  String? _decimalsError;

  bool get _isEditingExisting =>
      widget.initial != null && widget.initial!.fieldCode.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    final f = widget.initial;
    _label = TextEditingController(text: f?.label ?? '');
    _minValue = TextEditingController(text: f?.minValue?.toString() ?? '');
    _maxValue = TextEditingController(text: f?.maxValue?.toString() ?? '');
    _decimalPlaces = TextEditingController(
      text: (f?.decimalPlaces ?? 0).toString(),
    );
    _fieldCode = f?.fieldCode ?? '';
    _inputType = f?.inputType.isNotEmpty == true ? f!.inputType : 'SELECT';
    _optionSetCode = f?.optionSetCode ?? '';
    final hasUnitSet = widget.allOptionSets.any(
      (s) => s.code.toUpperCase() == 'UNIT',
    );
    _unitSetCode = f != null ? f.unitSetCode : (hasUnitSet ? 'UNIT' : '');
    _required = f?.required ?? false;
    _requiredForStatuses = Set<String>.from(f?.requiredForStatuses ?? const []);
    _dependsOnFieldCode = f?.dependsOnFieldCode ?? '';
    _dependsOnValueCode = f?.dependsOnValueCode ?? '';
    _allowMultiple = f?.allowMultiple ?? false;
  }

  @override
  void dispose() {
    _label.dispose();
    _minValue.dispose();
    _maxValue.dispose();
    _decimalPlaces.dispose();
    _labelFocus.dispose();
    _optionSetFocus.dispose();
    _minFocus.dispose();
    _maxFocus.dispose();
    _decimalsFocus.dispose();
    super.dispose();
  }

  List<String> _dependencyValuesFor(String parentCode) {
    if (parentCode.isEmpty) return const <String>[];
    final parent = widget.otherFields
        .where((f) => f.fieldCode == parentCode)
        .firstOrNull;
    if (parent == null) return const <String>[];
    // gate-allow: codes - wire values for a BOOLEAN field's dependency values, not taxonomy.
    if (parent.inputType == 'BOOLEAN') return const <String>['TRUE', 'FALSE'];
    final set = widget.allOptionSets
        .where((s) => s.code == parent.optionSetCode)
        .firstOrNull;
    if (set == null) return parent.allowedValues;
    return set.values
        .where((v) => v.status.trim().toUpperCase() == 'ACTIVE')
        .map((v) => v.code)
        .toList(growable: false);
  }

  String _dependencyValueLabel(
    UiStrings strings,
    String parentCode,
    String valueCode,
    String languageCode,
  ) {
    final parent = widget.otherFields
        .where((f) => f.fieldCode == parentCode)
        .firstOrNull;
    if (parent != null && parent.optionSetCode.isNotEmpty) {
      final set = widget.allOptionSets
          .where((s) => s.code == parent.optionSetCode)
          .firstOrNull;
      final opt = set?.values.where((v) => v.code == valueCode).firstOrNull;
      if (opt != null) {
        final localized = opt.labelFor(languageCode).trim();
        if (localized.isNotEmpty) return localized;
        if (opt.label.trim().isNotEmpty) return opt.label.trim();
      }
    }
    return referenceCodeLabel(strings, null, valueCode);
  }

  void _submit(UiStrings strings) {
    final label = _label.text.trim();
    final code = _isEditingExisting ? _fieldCode : slugIssueFieldCode(label);
    final usesOptions = _inputType == 'SELECT' || _inputType == 'MULTI_SELECT';
    final isNumber = _inputType == 'NUMBER';

    String? labelErr;
    String? optionErr;
    String? minErr;
    String? maxErr;
    String? decimalsErr;

    if (label.isEmpty || code.isEmpty) {
      labelErr = strings(CommonKeys.validationRequired);
    } else if (widget.existingCodes.contains(code.toUpperCase())) {
      labelErr = strings(CommonKeys.validationRequired);
    }

    if (usesOptions && _optionSetCode.trim().isEmpty) {
      optionErr = strings(CommonKeys.validationRequired);
    }

    double? parsedMin;
    double? parsedMax;
    if (isNumber) {
      final rawMin = _minValue.text.trim();
      final rawMax = _maxValue.text.trim();
      parsedMin = rawMin.isEmpty ? null : double.tryParse(rawMin);
      parsedMax = rawMax.isEmpty ? null : double.tryParse(rawMax);
      if (rawMin.isNotEmpty && parsedMin == null) {
        minErr = strings(CommonKeys.validationRequired);
      }
      if (rawMax.isNotEmpty && parsedMax == null) {
        maxErr = strings(CommonKeys.validationRequired);
      }
      if (parsedMin != null && parsedMax != null && parsedMin >= parsedMax) {
        minErr ??= strings(CommonKeys.validationRequired);
      }
      final rawDecimals = _decimalPlaces.text.trim();
      final decimals = rawDecimals.isEmpty ? 0 : int.tryParse(rawDecimals);
      if (decimals == null || decimals < 0 || decimals > 3) {
        decimalsErr = strings(CommonKeys.validationRequired);
      }
    }

    setState(() {
      _labelError = labelErr;
      _optionSetError = optionErr;
      _minError = minErr;
      _maxError = maxErr;
      _decimalsError = decimalsErr;
    });

    if (labelErr != null) {
      _labelFocus.requestFocus();
      return;
    }
    if (optionErr != null) {
      _optionSetFocus.requestFocus();
      return;
    }
    if (minErr != null) {
      _minFocus.requestFocus();
      return;
    }
    if (maxErr != null) {
      _maxFocus.requestFocus();
      return;
    }
    if (decimalsErr != null) {
      _decimalsFocus.requestFocus();
      return;
    }

    final selectedSet = widget.optionSets
        .where((s) => s.code == _optionSetCode)
        .firstOrNull;
    final derivedAllowed = usesOptions && selectedSet != null
        ? selectedSet.values
              .where((v) => v.status.trim().toUpperCase() == 'ACTIVE')
              .map((v) => v.code)
              .toList(growable: false)
        : const <String>[];

    Navigator.of(context).pop(
      IssueField(
        id: widget.initial?.id,
        fieldCode: code,
        fieldRole: widget.initial?.fieldRole ?? '',
        label: label,
        translations: widget.initial?.translations ?? const {},
        inputType: _inputType,
        optionSetCode: usesOptions ? _optionSetCode : '',
        unitSetCode: isNumber ? _unitSetCode : '',
        required: _required,
        requiredForStatuses: _requiredForStatuses.toList(growable: false),
        minValue: isNumber ? parsedMin : null,
        maxValue: isNumber ? parsedMax : null,
        decimalPlaces: isNumber
            ? (int.tryParse(_decimalPlaces.text.trim()) ?? 0)
            : 0,
        dependsOnFieldCode: _dependsOnFieldCode == code
            ? ''
            : _dependsOnFieldCode,
        dependsOnValueCode:
            _dependsOnFieldCode.isEmpty || _dependsOnFieldCode == code
            ? ''
            : _dependsOnValueCode,
        allowMultiple: _allowMultiple,
        allowFreeText: false,
        sortOrder: widget.initial?.sortOrder ?? 0,
        allowedValues: derivedAllowed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final languageCode = Localizations.localeOf(context).languageCode;
    final inputTypeRecords = ref.watch(enumsProvider(inputTypeEnum)).value;
    final servedInputTypes = <String>[
      for (final r in inputTypeRecords ?? const <ReferenceRecord>[])
        if (r.selectable) r.code,
    ];
    final inputTypeCodes = servedInputTypes;
    final inputTypesLoading = servedInputTypes.isEmpty;

    final resultRecords = ref.watch(enumsProvider('result')).value;
    final resultCodes = widget.resultOptions.isNotEmpty
        ? widget.resultOptions
        : <String>[
            for (final r in resultRecords ?? const <ReferenceRecord>[])
              if (r.selectable) r.code,
          ];

    final usesOptions = _inputType == 'SELECT' || _inputType == 'MULTI_SELECT';
    final isNumber = _inputType == 'NUMBER';
    final selectedSet = widget.optionSets
        .where((s) => s.code == _optionSetCode)
        .firstOrNull;
    final allowedValues = selectedSet == null
        ? const <OptionValue>[]
        : selectedSet.values
              .where((v) => v.status.trim().toUpperCase() == 'ACTIVE')
              .toList(growable: false);

    final unitSets = widget.allOptionSets
        .where(
          (s) =>
              s.code.toUpperCase() == 'UNIT' ||
              s.domainKey.toUpperCase() == 'UNIT',
        )
        .toList(growable: false);
    final depValues = _dependencyValuesFor(_dependsOnFieldCode);

    return PtSheet(
      key: const Key('issue-field-editor-sheet'),
      title: widget.initial == null
          ? strings(PlatformAdminKeys.buttonItemAdd)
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
                    PtField(
                      key: const Key('issue-field-label'),
                      label: '${strings(PlatformAdminKeys.fieldItemLabelEn)} *',
                      controller: _label,
                      focusNode: _labelFocus,
                      errorText: _labelError,
                      onChanged: (v) {
                        setState(() {
                          _labelError = null;
                          if (!_isEditingExisting) {
                            _fieldCode = slugIssueFieldCode(v);
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      strings(PlatformAdminKeys.fieldIssueCode),
                      style: type.meta.copyWith(color: PtPalette.ink),
                    ),
                    const SizedBox(height: 6),
                    PtSurface(
                      key: const Key('issue-field-code'),
                      tone: PtSurfaceTone.sunken,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _fieldCode.isEmpty ? '—' : _fieldCode,
                          style: type.body.copyWith(color: PtPalette.muted),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      strings(PlatformAdminKeys.fieldIssueInputType),
                      style: type.meta.copyWith(color: PtPalette.ink),
                    ),
                    const SizedBox(height: 6),
                    if (inputTypesLoading)
                      const PtSkeleton(
                        key: Key('issue-field-input-type-loading'),
                        width: double.infinity,
                        height: 56,
                      )
                    else
                      DropdownButtonFormField<String>(
                        key: const Key('issue-field-input-type'),
                        initialValue: inputTypeCodes.contains(_inputType)
                            ? _inputType
                            : inputTypeCodes.first,
                        isExpanded: true,
                        style: type.body,
                        decoration: _dropdownDecoration(hasError: false),
                        items: [
                          for (final code in inputTypeCodes)
                            DropdownMenuItem<String>(
                              value: code,
                              child: Text(
                                referenceCodeLabel(
                                  strings,
                                  inputTypeRecords,
                                  code,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _inputType = v);
                        },
                      ),
                    if (usesOptions) ...[
                      const SizedBox(height: 14),
                      Text(
                        '${strings(PlatformAdminKeys.fieldIssueOptionSet)} *',
                        style: type.meta.copyWith(color: PtPalette.ink),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        key: const Key('issue-field-option-set'),
                        focusNode: _optionSetFocus,
                        initialValue:
                            widget.optionSets.any(
                              (s) => s.code == _optionSetCode,
                            )
                            ? _optionSetCode
                            : '',
                        isExpanded: true,
                        style: type.body,
                        decoration: _dropdownDecoration(
                          hasError: _optionSetError != null,
                        ),
                        items: [
                          DropdownMenuItem<String>(
                            value: '',
                            child: Text(
                              strings(PlatformAdminKeys.labelEvidenceTypeNone),
                              style: type.body.copyWith(color: PtPalette.muted),
                            ),
                          ),
                          for (final set in widget.optionSets)
                            DropdownMenuItem<String>(
                              value: set.code,
                              child: Text(
                                set.nameFor(languageCode).isNotEmpty
                                    ? set.nameFor(languageCode)
                                    : set.code,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() {
                          _optionSetCode = v ?? '';
                          _optionSetError = null;
                        }),
                      ),
                      if (_optionSetError != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _optionSetError!,
                          style: type.micro.copyWith(color: PtPalette.danger),
                        ),
                      ],
                      if (allowedValues.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          key: const Key('issue-field-allowed-values'),
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final val in allowedValues)
                              PtPill(
                                label: val.labelFor(languageCode).isNotEmpty
                                    ? val.labelFor(languageCode)
                                    : val.code,
                                showDot: false,
                              ),
                          ],
                        ),
                      ],
                    ],
                    if (isNumber) ...[
                      if (unitSets.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          strings(PlatformAdminKeys.fieldItemMeasurementUnit),
                          style: type.meta.copyWith(color: PtPalette.ink),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          key: const Key('issue-field-unit-set'),
                          initialValue:
                              unitSets.any((s) => s.code == _unitSetCode)
                              ? _unitSetCode
                              : '',
                          isExpanded: true,
                          style: type.body,
                          decoration: _dropdownDecoration(hasError: false),
                          items: [
                            DropdownMenuItem<String>(
                              value: '',
                              child: Text(
                                strings(
                                  PlatformAdminKeys.labelEvidenceTypeNone,
                                ),
                                style: type.body.copyWith(
                                  color: PtPalette.muted,
                                ),
                              ),
                            ),
                            for (final set in unitSets)
                              DropdownMenuItem<String>(
                                value: set.code,
                                child: Text(
                                  set.nameFor(languageCode).isNotEmpty
                                      ? set.nameFor(languageCode)
                                      : set.code,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _unitSetCode = v ?? ''),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: PtField(
                                key: const Key('issue-field-min'),
                                label: strings(
                                  PlatformAdminKeys.fieldMeasureMin,
                                ),
                                controller: _minValue,
                                focusNode: _minFocus,
                                errorText: _minError,
                                onChanged: (_) =>
                                    setState(() => _minError = null),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: PtField(
                                key: const Key('issue-field-max'),
                                label: strings(
                                  PlatformAdminKeys.fieldMeasureMax,
                                ),
                                controller: _maxValue,
                                focusNode: _maxFocus,
                                errorText: _maxError,
                                onChanged: (_) =>
                                    setState(() => _maxError = null),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: PtField(
                                key: const Key('issue-field-decimals'),
                                label: strings(
                                  PlatformAdminKeys.fieldIssueDecimalPlaces,
                                ),
                                controller: _decimalPlaces,
                                focusNode: _decimalsFocus,
                                errorText: _decimalsError,
                                onChanged: (_) =>
                                    setState(() => _decimalsError = null),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _EditorToggleChip(
                          key: const Key('issue-field-required'),
                          label: strings(CommonKeys.validationRequired),
                          selected: _required,
                          onTap: () => setState(() => _required = !_required),
                        ),
                        _EditorToggleChip(
                          key: const Key('issue-field-allow-multiple'),
                          label: strings(
                            PlatformAdminKeys.fieldIssueAllowMultiple,
                          ),
                          selected: _allowMultiple,
                          onTap: () =>
                              setState(() => _allowMultiple = !_allowMultiple),
                        ),
                      ],
                    ),
                    if (resultCodes.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        strings(
                          PlatformAdminKeys.fieldIssueRequiredForStatuses,
                        ),
                        style: type.meta.copyWith(color: PtPalette.ink),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        key: const Key('issue-field-required-for'),
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final code in resultCodes)
                            _EditorToggleChip(
                              key: Key('issue-field-req-for-$code'),
                              label: referenceCodeLabel(
                                strings,
                                resultRecords,
                                code,
                              ),
                              selected: _requiredForStatuses.contains(code),
                              onTap: () => setState(() {
                                if (_requiredForStatuses.contains(code)) {
                                  _requiredForStatuses.remove(code);
                                } else {
                                  _requiredForStatuses.add(code);
                                }
                              }),
                            ),
                        ],
                      ),
                    ],
                    if (widget.otherFields.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        strings(PlatformAdminKeys.fieldIssueDependsOn),
                        style: type.meta.copyWith(color: PtPalette.ink),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        key: const Key('issue-field-depends-on'),
                        initialValue:
                            widget.otherFields.any(
                              (f) => f.fieldCode == _dependsOnFieldCode,
                            )
                            ? _dependsOnFieldCode
                            : '',
                        isExpanded: true,
                        style: type.body,
                        decoration: _dropdownDecoration(hasError: false),
                        items: [
                          DropdownMenuItem<String>(
                            value: '',
                            child: Text(
                              strings(PlatformAdminKeys.labelEvidenceTypeNone),
                              style: type.body.copyWith(color: PtPalette.muted),
                            ),
                          ),
                          for (final other in widget.otherFields)
                            DropdownMenuItem<String>(
                              value: other.fieldCode,
                              child: Text(
                                other.labelFor(languageCode).isNotEmpty
                                    ? other.labelFor(languageCode)
                                    : other.fieldCode,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() {
                          _dependsOnFieldCode = v ?? '';
                          _dependsOnValueCode = '';
                        }),
                      ),
                      if (depValues.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          strings(PlatformAdminKeys.fieldIssueDependsOnValue),
                          style: type.meta.copyWith(color: PtPalette.ink),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          key: const Key('issue-field-depends-value'),
                          initialValue: depValues.contains(_dependsOnValueCode)
                              ? _dependsOnValueCode
                              : '',
                          isExpanded: true,
                          style: type.body,
                          decoration: _dropdownDecoration(hasError: false),
                          items: [
                            DropdownMenuItem<String>(
                              value: '',
                              child: Text(
                                strings(
                                  PlatformAdminKeys.labelEvidenceTypeNone,
                                ),
                                style: type.body.copyWith(
                                  color: PtPalette.muted,
                                ),
                              ),
                            ),
                            for (final val in depValues)
                              DropdownMenuItem<String>(
                                value: val,
                                child: Text(
                                  _dependencyValueLabel(
                                    strings,
                                    _dependsOnFieldCode,
                                    val,
                                    languageCode,
                                  ),
                                ),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _dependsOnValueCode = v ?? ''),
                        ),
                      ],
                    ],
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
                  variant: PtButtonVariant.tonal,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 10),
                PtButton(
                  key: const Key('issue-field-editor-save'),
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

  InputDecoration _dropdownDecoration({required bool hasError}) =>
      InputDecoration(
        filled: true,
        fillColor: PtPalette.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PtShape.field),
          borderSide: BorderSide(
            color: hasError ? PtPalette.danger : PtPalette.border,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PtShape.field),
          borderSide: BorderSide(
            color: hasError ? PtPalette.danger : PtPalette.focus,
            width: 2,
          ),
        ),
      );
}

class _EditorToggleChip extends StatelessWidget {
  const _EditorToggleChip({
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
