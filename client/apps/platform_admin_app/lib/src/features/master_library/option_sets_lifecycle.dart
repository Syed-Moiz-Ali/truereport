import 'package:core/core.dart';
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

/// Outcome of a duplicate flow: the new DRAFT set plus any value-copy misses.
class OptionSetDuplicateResult {
  const OptionSetDuplicateResult({
    required this.set,
    this.failedValues = 0,
    this.firstError,
  });

  final OptionSet set;
  final int failedValues;
  final Object? firstError;
}

/// Preview then copy a set as an independent DRAFT (`_COPY` code, active
/// values only, value-label translations carried over).
///
/// The preview is the point: duplication silently skipping retired values or
/// sharing anything with the source would be a surprise, so the sheet states
/// the target identity, the copied/skipped counts and that the copy is a draft.
/// The copy is renamed, so the source's name translations are deliberately not
/// carried: an overlay must match its source text, and the translation desk
/// treats the renamed copy as untranslated (visible as the n/3 coverage pill).
class OptionSetDuplicateSheet extends ConsumerStatefulWidget {
  const OptionSetDuplicateSheet({
    super.key,
    required this.set,
    required this.existingCodes,
  });

  final OptionSet set;
  final Set<String> existingCodes;

  @override
  ConsumerState<OptionSetDuplicateSheet> createState() =>
      _OptionSetDuplicateSheetState();
}

class _OptionSetDuplicateSheetState
    extends ConsumerState<OptionSetDuplicateSheet> {
  bool _submitting = false;
  Map<String, String> _fieldErrors = const <String, String>{};
  List<String> _issues = const <String>[];

  OptionSet get _source => widget.set;

  List<OptionValue> get _copied => duplicateCopyValues(_source);

  List<OptionValue> get _skipped => duplicateSkippedValues(_source);

  String get _code => mintCopyCode(_source.code, widget.existingCodes);

  String _copyName(UiStrings strings) =>
      '${_source.nameEn} (${strings(CommonKeys.buttonCopy)})';

  Future<void> _copy(UiStrings strings) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _fieldErrors = const <String, String>{};
      _issues = const <String>[];
    });
    try {
      final actions = ref.read(platformConfigActionsProvider);
      final created = await actions.createOptionSet({
        'code': _code,
        'name': _copyName(strings),
        'setKind': 'BUSINESS',
        'status': 'DRAFT',
      });
      var failed = 0;
      Object? firstError;
      for (final value in _copied) {
        try {
          await actions.addOptionValue(created.id, {
            'code': value.code,
            'label': value.labelEn,
            'sortOrder': value.sortOrder,
            if (value.metadataJson.isNotEmpty)
              'metadataJson': value.metadataJson,
            if (value.translations.isNotEmpty)
              'translations': value.translations,
          });
        } on Object catch (error) {
          failed++;
          firstError ??= error;
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(
        OptionSetDuplicateResult(
          set: created,
          failedValues: failed,
          firstError: firstError,
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      final fieldErrors = optionSetFieldIssueMessages(strings, error);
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
    final type = context.ptType;
    return PtSheet(
      key: const Key('option-set-duplicate-sheet'),
      title: strings(CommonKeys.buttonCopy),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OptionSetFlowIdentity(title: _source.nameEn, code: _source.code),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.arrow_back_rounded
                    : Icons.arrow_forward_rounded,
                size: 18,
                color: PtPalette.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    _code,
                    key: const Key('option-set-duplicate-code'),
                    style: type.meta.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              PtPill(
                label: strings(PlatformAdminKeys.checklistStatusDraft),
                showDot: false,
              ),
            ],
          ),
          if (_fieldErrors['code'] != null) ...[
            const SizedBox(height: 4),
            Text(
              _fieldErrors['code']!,
              style: type.micro.copyWith(color: PtPalette.danger),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  strings(PlatformAdminKeys.sectionOptionSetValues),
                  style: type.meta,
                ),
              ),
              Text('${_copied.length}', style: type.number),
            ],
          ),
          if (_skipped.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings(PlatformAdminKeys.checklistStatusRetired),
                    style: type.meta,
                  ),
                ),
                Text('${_skipped.length}', style: type.number),
              ],
            ),
          ],
          if (_issues.isNotEmpty) ...[
            const SizedBox(height: 14),
            PtBanner(
              key: const Key('option-set-duplicate-issues'),
              tone: PtTone.danger,
              message: _issues.join('\n'),
            ),
          ],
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
                key: const Key('option-set-duplicate-confirm'),
                label: strings(CommonKeys.buttonCopy),
                onPressed: _submitting ? null : () => _copy(strings),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
