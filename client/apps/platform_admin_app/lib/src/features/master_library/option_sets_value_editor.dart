import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'option_sets_editor_parts.dart';
import 'option_sets_logic.dart';

/// One value as submitted by the value editor.
class OptionValueEditDraft {
  const OptionValueEditDraft({
    required this.label,
    required this.code,
    this.translations = const <String, String>{},
  });

  final String label;
  final String code;
  final Map<String, String> translations;
}

/// Label + stable code editor for one option value.
///
/// Codes are derived from the label on create and frozen afterwards: stored
/// answers key on the code, so a label edit never changes it.
class OptionValueEditorSheet extends ConsumerStatefulWidget {
  const OptionValueEditorSheet({
    super.key,
    this.initial,
    required this.codeLocked,
    required this.onSubmit,
  });

  final OptionValue? initial;
  final bool codeLocked;
  final Future<void> Function(OptionValueEditDraft draft) onSubmit;

  @override
  ConsumerState<OptionValueEditorSheet> createState() =>
      _OptionValueEditorSheetState();
}

class _OptionValueEditorSheetState
    extends ConsumerState<OptionValueEditorSheet> {
  late final TextEditingController _label;
  late final Map<String, TextEditingController> _translations;
  final _labelFocus = FocusNode();
  String? _labelError;
  List<String> _issues = const <String>[];
  bool _submitting = false;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _label = TextEditingController(text: widget.initial?.labelEn ?? '');
    final labels =
        widget.initial?.translations['label'] ?? const <String, String>{};
    _translations = <String, TextEditingController>{
      for (final language in bundledLanguages)
        if (language.code != 'en')
          language.code: TextEditingController(text: labels[language.code]),
    };
  }

  @override
  void dispose() {
    _label.dispose();
    for (final controller in _translations.values) {
      controller.dispose();
    }
    _labelFocus.dispose();
    super.dispose();
  }

  Map<String, String> get _translationValues => <String, String>{
    for (final entry in _translations.entries)
      if (entry.value.text.trim().isNotEmpty)
        entry.key: entry.value.text.trim(),
  };

  String get _code => widget.codeLocked && widget.initial != null
      ? widget.initial!.code
      : slugOptionCode(_label.text);

  Future<void> _submit(UiStrings strings) async {
    if (_submitting) return;
    final label = _label.text.trim();
    final code = _code;
    if (label.isEmpty || code.isEmpty) {
      setState(() => _labelError = strings(CommonKeys.validationRequired));
      _labelFocus.requestFocus();
      return;
    }
    setState(() {
      _labelError = null;
      _issues = const <String>[];
      _submitting = true;
    });
    try {
      await widget.onSubmit(
        OptionValueEditDraft(
          label: label,
          code: code,
          translations: _translationValues,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _issues = <String>[optionSetProblemText(strings, error)]);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;

    return PtSheet(
      key: const Key('option-value-editor-sheet'),
      title: _isEditing
          ? strings(PlatformAdminKeys.buttonOptionValueEdit)
          : strings(PlatformAdminKeys.buttonOptionValueAdd),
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
                    key: const Key('option-value-label'),
                    label:
                        '${strings(PlatformAdminKeys.fieldOptionValueLabel)} *',
                    controller: _label,
                    focusNode: _labelFocus,
                    errorText: _labelError,
                    onChanged: (_) => setState(() => _labelError = null),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings(PlatformAdminKeys.fieldOptionValueCode),
                          style: type.meta,
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _code.isEmpty ? '—' : _code,
                          key: const Key('option-value-code'),
                          style: type.meta.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (widget.codeLocked) ...[
                    const SizedBox(height: 4),
                    Text(
                      strings(PlatformAdminKeys.optionSetsCodeImmutable),
                      style: type.micro.copyWith(color: PtPalette.muted),
                    ),
                  ],
                  const SizedBox(height: 12),
                  OptionSetTranslationsEditor(controllers: _translations),
                  if (_issues.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    PtBanner(
                      key: const Key('option-value-editor-issues'),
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
                key: const Key('option-value-editor-save'),
                label: strings(CommonKeys.buttonSave),
                onPressed: _submitting ? null : () => _submit(strings),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
