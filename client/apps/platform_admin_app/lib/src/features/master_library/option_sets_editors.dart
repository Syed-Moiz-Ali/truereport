import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_primitives.dart';
import 'option_sets_editor_parts.dart';
import 'option_sets_logic.dart';

/// One value authored in the create sheet, submitted after the set exists.
class OptionValueDraft {
  const OptionValueDraft({
    required this.label,
    required this.code,
    this.translations = const <String, String>{},
  });

  final String label;
  final String code;
  final Map<String, String> translations;
}

/// What the set editor returns to the page.
class OptionSetDraft {
  const OptionSetDraft({
    required this.name,
    required this.code,
    required this.active,
    required this.translations,
    this.values = const <OptionValueDraft>[],
  });

  final String name;
  final String code;
  final bool active;
  final Map<String, String> translations;
  final List<OptionValueDraft> values;
}

/// Create/edit sheet for one option set.
///
/// Creation is BUSINESS-only: kind is never offered, so STATUS/ENUM cannot
/// even be attempted from the UI; the server's truthful 422 would render in
/// [_issues] if it ever answered one.
class OptionSetEditorSheet extends ConsumerStatefulWidget {
  const OptionSetEditorSheet({
    super.key,
    this.initial,
    this.existingCodes = const <String>{},
    required this.onSubmit,
  });

  final OptionSet? initial;
  final Set<String> existingCodes;
  final Future<void> Function(OptionSetDraft draft) onSubmit;

  @override
  ConsumerState<OptionSetEditorSheet> createState() =>
      _OptionSetEditorSheetState();
}

class _OptionSetEditorSheetState extends ConsumerState<OptionSetEditorSheet> {
  late final TextEditingController _name;
  late final Map<String, TextEditingController> _translations;
  final List<OptionSetDraftValueRow> _values = <OptionSetDraftValueRow>[];
  final _nameFocus = FocusNode();
  late bool _active;
  Map<String, String> _fieldErrors = const <String, String>{};
  List<String> _issues = const <String>[];
  bool _submitting = false;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.nameEn ?? '');
    _active = initial == null
        ? true
        : initial.status.trim().toUpperCase() == 'ACTIVE';
    final names = initial?.translations['name'] ?? const <String, String>{};
    _translations = <String, TextEditingController>{
      for (final language in bundledLanguages)
        if (language.code != 'en')
          language.code: TextEditingController(
            text: names[language.code] ?? '',
          ),
    };
  }

  @override
  void dispose() {
    _name.dispose();
    for (final controller in _translations.values) {
      controller.dispose();
    }
    for (final row in _values) {
      row.dispose();
    }
    _nameFocus.dispose();
    super.dispose();
  }

  String get _code =>
      _isEditing ? widget.initial!.code : slugOptionCode(_name.text);

  void _addValueRow() {
    setState(() => _values.add(OptionSetDraftValueRow()));
  }

  void _removeValueRow(int index) {
    setState(() => _values.removeAt(index).dispose());
  }

  void _moveValueRow(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _values.length) return;
    setState(() {
      final row = _values.removeAt(index);
      _values.insert(target, row);
    });
  }

  Future<void> _submit(UiStrings strings) async {
    if (_submitting) return;
    final name = _name.text.trim();
    final code = _code;
    final errors = <String, String>{};
    if (name.isEmpty) {
      errors['name'] = strings(CommonKeys.validationRequired);
    }
    if (!_isEditing && code.isEmpty) {
      errors['code'] = strings(CommonKeys.validationRequired);
    } else if (!_isEditing &&
        widget.existingCodes.contains(code.toUpperCase())) {
      errors['code'] = strings(PlatformAdminKeys.referenceErrorExists);
    }
    final seenCodes = <String>{};
    for (final row in _values) {
      final valueCode = slugOptionCode(row.label.text);
      row.error = valueCode.isEmpty
          ? strings(CommonKeys.validationRequired)
          : !seenCodes.add(valueCode)
          ? strings(PlatformAdminKeys.referenceErrorExists)
          : null;
      if (row.error != null) errors['values'] = row.error!;
    }
    setState(() {
      _fieldErrors = errors;
      _issues = const <String>[];
    });
    if (errors.isNotEmpty) {
      _nameFocus.requestFocus();
      return;
    }

    setState(() => _submitting = true);
    try {
      await widget.onSubmit(
        OptionSetDraft(
          name: name,
          code: code,
          active: _active,
          translations: <String, String>{
            'en': name,
            for (final entry in _translations.entries)
              if (entry.value.text.trim().isNotEmpty)
                entry.key: entry.value.text.trim(),
          },
          values: _isEditing
              ? const <OptionValueDraft>[]
              : <OptionValueDraft>[
                  for (final row in _values)
                    OptionValueDraft(
                      label: row.label.text.trim(),
                      code: slugOptionCode(row.label.text),
                      translations: row.translationValues,
                    ),
                ],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      final fieldErrors = optionSetFieldIssueMessages(strings, error);
      // A 409 on the set code is about the code field even though the server
      // sends no field issue: show it where the user can act on it.
      if (fieldErrors.isEmpty &&
          error is AppFailure &&
          error.code == 'OPTION_SET_EXISTS') {
        fieldErrors['code'] = optionSetProblemText(strings, error);
      }
      setState(() {
        _fieldErrors = fieldErrors;
        _issues = fieldErrors.isEmpty
            ? <String>[optionSetProblemText(strings, error)]
            : const <String>[];
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);

    return PtSheet(
      key: const Key('option-set-editor-sheet'),
      title: _isEditing
          ? strings(CommonKeys.buttonEdit)
          : strings(PlatformAdminKeys.buttonOptionSetAdd),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PtField(
                      key: const Key('option-set-name'),
                      label: '${strings(PlatformAdminKeys.fieldItemLabelEn)} *',
                      controller: _name,
                      focusNode: _nameFocus,
                      errorText: _fieldErrors['name'],
                      onChanged: (_) => setState(() => _fieldErrors = const {}),
                    ),
                    const SizedBox(height: 10),
                    OptionSetCodeLine(
                      label: strings(PlatformAdminKeys.fieldIssueCode),
                      code: _code,
                      codeKey: const Key('option-set-code'),
                      error: _fieldErrors['code'],
                    ),
                    if (!_isEditing) ...[
                      const SizedBox(height: 12),
                      OptionSetTranslationsEditor(controllers: _translations),
                      const SizedBox(height: 14),
                      OptionSetValuesEditor(
                        rows: _values,
                        onAdd: _addValueRow,
                        onRemove: _removeValueRow,
                        onMove: _moveValueRow,
                        error: _fieldErrors['values'],
                      ),
                      const SizedBox(height: 10),
                      OptionSetActiveToggle(
                        active: _active,
                        onChanged: (value) => setState(() => _active = value),
                      ),
                    ] else if (_active ||
                        widget.initial!.status.trim().toUpperCase() !=
                            'RETIRED') ...[
                      const SizedBox(height: 10),
                      OptionSetActiveToggle(
                        active: _active,
                        onChanged: (value) => setState(() => _active = value),
                      ),
                    ],
                    if (_issues.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      PtBanner(
                        key: const Key('option-set-editor-issues'),
                        tone: PtTone.danger,
                        message: _issues.join('\n'),
                      ),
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
                  variant: PtButtonVariant.ghost,
                  onPressed: _submitting
                      ? null
                      : () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                PtButton(
                  key: const Key('option-set-editor-save'),
                  label: strings(CommonKeys.buttonSave),
                  onPressed: _submitting ? null : () => _submit(strings),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
