import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';

import '../../platform_providers.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'inline_translation_field.dart';
import 'inline_translation_models.dart';

/// Per-language tabs for one dynamic-content editor.
///
/// The source tab hosts the editor's existing English form ([sourceContent]).
/// Every other bundled language gets one field editor per [fields] entry with
/// an inline state badge and, once [entityId] exists, Generate / Save /
/// Approve / Reject actions backed by the existing content translation API.
/// While creating (no [entityId]) the tabs only collect text: the parent sends
/// it in the create payload.
///
/// [onTranslationsChanged] always receives the *dirty* edits (text differing
/// from the last server-known value), so a parent save can flush them without
/// re-writing already saved rows. [onChanged] fires after any server write so
/// the parent can refresh its providers.
class InlineTranslationTabs extends ConsumerStatefulWidget {
  const InlineTranslationTabs({
    super.key,
    required this.entityType,
    required this.fields,
    required this.sourceContent,
    this.entityId,
    this.initialTranslations = const <String, Map<String, String>>{},
    this.onTranslationsChanged,
    this.onChanged,
    this.sourceCode = 'en',
  });

  final String entityType;
  final String? entityId;
  final List<TranslationFieldSpec> fields;
  final Widget sourceContent;
  final Map<String, Map<String, String>> initialTranslations;
  final ValueChanged<Map<String, Map<String, String>>>? onTranslationsChanged;
  final VoidCallback? onChanged;
  final String sourceCode;

  @override
  ConsumerState<InlineTranslationTabs> createState() =>
      _InlineTranslationTabsState();
}

class _InlineTranslationTabsState extends ConsumerState<InlineTranslationTabs> {
  static const String _separator = '\u0000';

  String _selected = 'en';
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String> _baselines = {};
  bool _resetting = false;

  List<BundledLanguage> get _targetLanguages => bundledLanguages
      .where((language) => language.code != widget.sourceCode)
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _selected = widget.sourceCode;
    _syncControllers();
  }

  @override
  void didUpdateWidget(covariant InlineTranslationTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    final identityChanged =
        oldWidget.entityId != widget.entityId ||
        oldWidget.initialTranslations != widget.initialTranslations;
    if (!identityChanged) return;
    _resetting = true;
    try {
      for (final entry in _controllers.entries) {
        final parts = entry.key.split(_separator);
        final initial = widget.initialTranslations[parts[0]]?[parts[1]] ?? '';
        _baselines[entry.key] = initial;
        entry.value.text = initial;
      }
    } finally {
      _resetting = false;
    }
    _notifyDirty();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _syncControllers() {
    for (final spec in widget.fields) {
      for (final language in _targetLanguages) {
        final key = _pairKey(spec.field, language.code);
        final initial =
            widget.initialTranslations[spec.field]?[language.code] ?? '';
        _baselines.putIfAbsent(key, () => initial);
        _controllers.putIfAbsent(key, () {
          final controller = TextEditingController(text: initial);
          controller.addListener(_onTextChanged);
          return controller;
        });
      }
    }
  }

  void _onTextChanged() {
    if (!mounted || _resetting) return;
    setState(() {});
    _notifyDirty();
  }

  void _notifyDirty() {
    final changed = widget.onTranslationsChanged;
    if (changed == null) return;
    final dirty = <String, Map<String, String>>{};
    for (final entry in _controllers.entries) {
      final text = entry.value.text.trim();
      if (text.isEmpty || text == (_baselines[entry.key] ?? '')) continue;
      final parts = entry.key.split(_separator);
      dirty.putIfAbsent(parts[0], () => <String, String>{})[parts[1]] = text;
    }
    changed(dirty);
  }

  static String _pairKey(String field, String lang) => '$field$_separator$lang';

  @override
  Widget build(BuildContext context) {
    _syncControllers();
    final languages = [
      for (final language in bundledLanguages)
        if (language.code == widget.sourceCode ||
            _targetLanguages.any((target) => target.code == language.code))
          language,
    ];
    final selected = languages.any((language) => language.code == _selected)
        ? _selected
        : widget.sourceCode;
    final active = languages.firstWhere(
      (language) => language.code == selected,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PtSegmented<String>(
          key: const Key('inline-translation-tab-bar'),
          values: [for (final language in languages) language.code],
          selected: selected,
          scrollable: true,
          labelOf: (code) => languages
              .firstWhere((language) => language.code == code)
              .nativeName,
          onChanged: (code) => setState(() => _selected = code),
        ),
        const SizedBox(height: 12),
        if (selected == widget.sourceCode)
          widget.sourceContent
        else
          _buildLanguagePanel(active),
      ],
    );
  }

  Widget _buildLanguagePanel(BundledLanguage language) {
    return Column(
      key: Key('inline-translation-panel-${language.code}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < widget.fields.length; i++) ...[
          if (i > 0) const Divider(height: 24),
          _buildField(widget.fields[i], language),
        ],
      ],
    );
  }

  Widget _buildField(TranslationFieldSpec spec, BundledLanguage language) {
    final key = _pairKey(spec.field, language.code);
    final controller = _controllers[key];
    if (controller == null) return const SizedBox.shrink();
    final entityId = widget.entityId;
    if (entityId == null) {
      // Create mode: no entity row exists yet, so only collect text.
      return Column(
        key: Key('inline-translation-field-${language.code}-${spec.field}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            spec.label,
            style: context.ptType.body.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: bundledIsRtlCode(language.code)
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: spec.multiline
                ? MultilineTranslationField(controller: controller)
                : PtField(
                    key: Key(
                      'inline-translation-input-${language.code}-${spec.field}',
                    ),
                    label: ref.watch(uiStringsProvider)(
                      PlatformAdminKeys.manualTranslationsTranslation,
                    ),
                    controller: controller,
                  ),
          ),
        ],
      );
    }
    return TranslationFieldEditor(
      key: Key('inline-translation-field-${language.code}-${spec.field}'),
      entityType: widget.entityType,
      entityId: entityId,
      lang: language.code,
      spec: spec,
      controller: controller,
      onServerRow: (text) {
        _baselines[key] = text;
        _notifyDirty();
        widget.onChanged?.call();
      },
    );
  }
}
