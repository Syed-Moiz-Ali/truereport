import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'option_label.dart';
import 'option_sets_editor_parts.dart';
import 'option_sets_logic.dart';

/// Confirmation before retiring a whole set.
///
/// Set retire has no server-side in-use guard or replacement parameter yet
/// (reported as a server delta), so this sheet never promises what the server
/// cannot do: it states the soft-retire semantics and surfaces any real error.
class RetireOptionSetSheet extends ConsumerStatefulWidget {
  const RetireOptionSetSheet({super.key, required this.set});

  final OptionSet set;

  @override
  ConsumerState<RetireOptionSetSheet> createState() =>
      _RetireOptionSetSheetState();
}

class _RetireOptionSetSheetState extends ConsumerState<RetireOptionSetSheet> {
  bool _submitting = false;
  Object? _error;

  Future<void> _retire() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(platformConfigActionsProvider)
          .retireOptionSet(widget.set.id);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    return PtSheet(
      key: const Key('option-set-retire-sheet'),
      title: strings(PlatformAdminKeys.buttonRetire),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OptionSetFlowIdentity(
            title: optionSetTitle(widget.set, languageCode),
            code: widget.set.code,
          ),
          const SizedBox(height: 12),
          Text(
            strings(PlatformAdminKeys.dialogRetireConfirm),
            style: context.ptType.body,
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            PtBanner(
              key: const Key('option-set-retire-error'),
              tone: PtTone.danger,
              message: optionSetProblemText(strings, _error!),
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
                key: const Key('option-set-retire-confirm'),
                label: strings(PlatformAdminKeys.buttonRetire),
                variant: PtButtonVariant.danger,
                onPressed: _submitting ? null : _retire,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Retire one value, with the replacement step the server requires when the
/// value is referenced.
///
/// The server is the only authority on "in use" (no dependency endpoint
/// exists), so the first attempt is the probe: an `OPTION_IN_USE` answer
/// reveals the replacement picker instead of dead-ending in a toast.
class RetireOptionValueSheet extends ConsumerStatefulWidget {
  const RetireOptionValueSheet({
    super.key,
    required this.set,
    required this.value,
  });

  final OptionSet set;
  final OptionValue value;

  @override
  ConsumerState<RetireOptionValueSheet> createState() =>
      _RetireOptionValueSheetState();
}

class _RetireOptionValueSheetState
    extends ConsumerState<RetireOptionValueSheet> {
  bool _submitting = false;
  bool _needsReplacement = false;
  String? _replacementCode;
  Object? _error;

  Future<void> _retire() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(platformConfigActionsProvider)
          .retireOptionValue(
            widget.set.id,
            widget.value.id,
            replacementCode: _replacementCode,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      final inUse = isOptionInUse(error);
      final candidates = retireReplacementCandidates(widget.set, widget.value);
      setState(() {
        _needsReplacement = _needsReplacement || inUse;
        // The dropdown requires a value that exists in its items: preselect
        // the first candidate instead of an invalid empty string.
        _replacementCode ??= candidates.isEmpty ? null : candidates.first.code;
        _error = error;
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final candidates = retireReplacementCandidates(widget.set, widget.value);
    final choices = <String, String>{
      for (final candidate in candidates)
        '${optionValueLabel(strings, candidate)} · ${candidate.code}':
            candidate.code,
    };
    String? selectedLabel;
    for (final entry in choices.entries) {
      if (entry.value == _replacementCode) selectedLabel = entry.key;
    }
    if (selectedLabel == null && choices.isNotEmpty) {
      selectedLabel = choices.keys.first;
    }

    return PtSheet(
      key: const Key('option-value-retire-sheet'),
      title: strings(PlatformAdminKeys.buttonRetire),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OptionSetFlowIdentity(
            title: optionValueLabel(strings, widget.value),
            code: widget.value.code,
          ),
          const SizedBox(height: 12),
          Text(
            strings(PlatformAdminKeys.dialogRetireConfirm),
            style: type.body,
          ),
          if (_needsReplacement) ...[
            const SizedBox(height: 14),
            PtBanner(
              key: const Key('option-value-retire-in-use'),
              tone: PtTone.warning,
              message: _error == null
                  ? strings(PlatformAdminKeys.dialogRetireConfirm)
                  : optionSetProblemText(strings, _error!),
            ),
            if (choices.isNotEmpty) ...[
              const SizedBox(height: 12),
              PtDropdown(
                key: const Key('option-value-retire-replacement'),
                label: strings(CommonKeys.optionActionReplace),
                value: selectedLabel ?? '',
                items: [...choices.keys],
                onChanged: (label) =>
                    setState(() => _replacementCode = choices[label]),
              ),
            ],
          ] else if (_error != null) ...[
            const SizedBox(height: 14),
            PtBanner(
              key: const Key('option-value-retire-error'),
              tone: PtTone.danger,
              message: optionSetProblemText(strings, _error!),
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
              if (_needsReplacement)
                PtButton(
                  key: const Key('option-value-retire-replace'),
                  label: strings(CommonKeys.optionActionReplace),
                  onPressed: _submitting || _replacementCode == null
                      ? null
                      : _retire,
                )
              else
                PtButton(
                  key: const Key('option-value-retire-confirm'),
                  label: strings(PlatformAdminKeys.buttonRetire),
                  variant: PtButtonVariant.danger,
                  onPressed: _submitting ? null : _retire,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
