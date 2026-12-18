import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../components/platform_nav.dart';
import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'item_field_option_picker_logic.dart';
import 'item_field_option_picker_rows.dart';
import 'option_sets_editors.dart';
import 'option_sets_logic.dart';
import 'option_sets_value_editor.dart';

/// Searchable option-set picker with inline value/set creation.
///
/// Existing values are grouped by set and previewed; create actions come from
/// the server capabilities (`canAddValue` per set, role gate for a new set), so
/// the picker never offers what the API would refuse. Returns the chosen set
/// code - a created value selects its set on the way back.
class IssueFieldOptionPickerSheet extends ConsumerStatefulWidget {
  const IssueFieldOptionPickerSheet({
    super.key,
    required this.selectedCode,
    this.fieldId,
  });

  final String selectedCode;
  final String? fieldId;

  @override
  ConsumerState<IssueFieldOptionPickerSheet> createState() =>
      _IssueFieldOptionPickerSheetState();
}

class _IssueFieldOptionPickerSheetState
    extends ConsumerState<IssueFieldOptionPickerSheet> {
  late final TextEditingController _search;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _search = TextEditingController();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _addValue(OptionSet set) async {
    final saved = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OptionValueEditorSheet(
        codeLocked: set.codeLocked,
        onSubmit: (draft) => _saveValue(set, draft),
      ),
    );
    if (saved == true && mounted) Navigator.of(context).pop(set.code);
  }

  Future<void> _saveValue(OptionSet set, OptionValueEditDraft draft) async {
    final order = set.values.isEmpty
        ? set.effectiveValuesCount
        : set.values.map((v) => v.sortOrder).reduce((a, b) => a > b ? a : b) +
              1;
    await ref.read(platformConfigActionsProvider).addOptionValue(set.id, {
      'code': draft.code,
      'label': draft.label,
      'sortOrder': order,
      if (draft.translations.isNotEmpty)
        'translations': {'label': draft.translations},
    });
  }

  Future<void> _createSet(List<OptionSet> known) async {
    String? createdCode;
    final saved = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OptionSetEditorSheet(
        existingCodes: {for (final set in known) set.code.toUpperCase()},
        onSubmit: (draft) async => createdCode = await _saveSet(draft),
      ),
    );
    if (saved == true && createdCode != null && mounted) {
      Navigator.of(context).pop(createdCode);
    }
  }

  Future<String> _saveSet(OptionSetDraft draft) async {
    final actions = ref.read(platformConfigActionsProvider);
    final created = await actions.createOptionSet({
      'code': draft.code,
      'name': draft.name,
      'setKind': 'BUSINESS',
      'status': draft.active ? 'ACTIVE' : 'DRAFT',
      if (draft.translations.isNotEmpty)
        'translations': {'name': draft.translations},
    });
    Object? valueError;
    for (var i = 0; i < draft.values.length; i++) {
      final value = draft.values[i];
      try {
        await actions.addOptionValue(created.id, {
          'code': value.code,
          'label': value.label,
          'sortOrder': i,
          if (value.translations.isNotEmpty)
            'translations': {'label': value.translations},
        });
      } on Object catch (error) {
        valueError ??= error;
      }
    }
    if (valueError != null && mounted) {
      final text =
          '${created.code}: ${optionSetProblemText(UiStrings.of(context), valueError)}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: PtPalette.danger,
          content: Text(
            text,
            style: context.ptType.body.copyWith(color: PtPalette.onAccent),
          ),
        ),
      );
    }
    return created.code;
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    final setsAsync = ref.watch(optionSetsProvider);
    final canCreate = platformWriteVisible(ref.watch(platformSubRoleProvider));

    return PtSheet(
      key: const Key('issue-field-option-picker'),
      title: strings(PlatformAdminKeys.fieldIssueOptionSet),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PickerSearchField(
              key: const Key('issue-field-picker-search'),
              label: strings(CommonKeys.filterSearch),
              hint: strings(PlatformAdminKeys.filterOptionSetsSearch),
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: setsAsync.when(
                loading: () => const PtSkeleton(
                  key: Key('issue-field-picker-loading'),
                  height: 220,
                ),
                error: (_, _) => PtError(
                  key: const Key('issue-field-picker-error'),
                  message: strings(CommonKeys.stateError),
                  retryLabel: strings(CommonKeys.buttonRetry),
                  onRetry: () => ref.invalidate(optionSetsProvider),
                ),
                data: (sets) => _buildSets(
                  strings,
                  languageCode,
                  sets,
                  canCreate: canCreate,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSets(
    UiStrings strings,
    String languageCode,
    List<OptionSet> sets, {
    required bool canCreate,
  }) {
    if (sets.isEmpty) {
      return SingleChildScrollView(
        child: PtEmpty(
          key: const Key('issue-field-picker-empty'),
          icon: Icons.layers_outlined,
          title: strings(CommonKeys.emptyTitle),
          message: strings(PlatformAdminKeys.checklistOptionSetsEmptyBody),
          action: canCreate
              ? PtButton(
                  key: const Key('issue-field-picker-create-set'),
                  label: strings(PlatformAdminKeys.buttonOptionSetAdd),
                  variant: PtButtonVariant.tonal,
                  icon: Icons.add_rounded,
                  onPressed: () => _createSet(sets),
                )
              : null,
        ),
      );
    }
    final groups = matchPickerSets(
      sets,
      query: _query,
      fieldId: widget.fieldId,
      selectedCode: widget.selectedCode,
    );
    return ListView(
      key: const Key('issue-field-picker-list'),
      shrinkWrap: true,
      children: [
        PickerNoneRow(
          selected: widget.selectedCode.isEmpty,
          onTap: () => Navigator.of(context).pop(''),
        ),
        const SizedBox(height: 8),
        if (groups.isEmpty)
          PtEmpty(
            key: const Key('issue-field-picker-no-results'),
            icon: Icons.search_off_rounded,
            title: strings(CommonKeys.emptySearch),
            message: strings(PlatformAdminKeys.filterOptionSetsSearch),
            action: PtButton(
              key: const Key('issue-field-picker-clear-search'),
              label: strings(PlatformAdminKeys.buttonClearFilters),
              variant: PtButtonVariant.tonal,
              onPressed: () {
                _search.clear();
                setState(() => _query = '');
              },
            ),
          )
        else
          PtSurface(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < groups.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  PickerSetHeader(
                    set: groups[i].set,
                    selected: groups[i].set.code == widget.selectedCode,
                    fieldScoped: isFieldScopedOptionSet(
                      groups[i].set,
                      widget.fieldId,
                    ),
                    languageCode: languageCode,
                    onSelect: () =>
                        Navigator.of(context).pop(groups[i].set.code),
                    onAddValue: groups[i].set.capabilities.canAddValue
                        ? () => _addValue(groups[i].set)
                        : null,
                  ),
                  for (final value in groups[i].values)
                    PickerValueRow(
                      setCode: groups[i].set.code,
                      value: value,
                      languageCode: languageCode,
                      onTap: () =>
                          Navigator.of(context).pop(groups[i].set.code),
                    ),
                  if (groups[i].values.isEmpty)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        40,
                        0,
                        16,
                        12,
                      ),
                      child: Text(
                        strings(
                          PlatformAdminKeys.checklistOptionSetsEmptyValues,
                        ),
                        style: context.ptType.meta.copyWith(
                          color: PtPalette.muted,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Search field that grows with its text instead of clipping at 200%.
///
/// [PtField] is a fixed 48 px control; the picker's search is the one field
/// where a 2x scale must stay readable, so it keeps the same frame (label
/// above, 14 px radius, palette colours) with a min-height instead.
class _PickerSearchField extends StatelessWidget {
  const _PickerSearchField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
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
        TextField(
          controller: controller,
          onChanged: onChanged,
          style: type.body,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            filled: true,
            fillColor: PtPalette.card,
            contentPadding: const EdgeInsetsDirectional.symmetric(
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
        ),
      ],
    );
  }
}
