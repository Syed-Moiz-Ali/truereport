import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../ui/pt_primitives.dart';
import 'option_sets_logic.dart';

/// Search, kind/status/scope filters and sort of the Inspection Options
/// listing.
///
/// The O5-01 scope filter only renders when the loaded sets mix ownership
/// (`showScope`): with one scope it could never split the list, and its short
/// labels still come from frozen keys (see [optionSetScopeLabel]).
class OptionSetsFilterBar extends StatelessWidget {
  const OptionSetsFilterBar({
    super.key,
    required this.query,
    required this.kind,
    required this.status,
    required this.scope,
    required this.sort,
    required this.searchController,
    required this.onQueryChanged,
    required this.onKindChanged,
    required this.onStatusChanged,
    required this.onScopeChanged,
    required this.onSortToggled,
    required this.onClear,
    this.showScope = false,
  });

  final String query;
  final OptionSetKindFilter kind;
  final OptionSetStatusFilter status;
  final OptionSetScopeFilter scope;
  final OptionSetSort sort;
  final TextEditingController searchController;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<OptionSetKindFilter> onKindChanged;
  final ValueChanged<OptionSetStatusFilter> onStatusChanged;
  final ValueChanged<OptionSetScopeFilter> onScopeChanged;
  final VoidCallback onSortToggled;
  final VoidCallback onClear;
  final bool showScope;

  bool get _hasFilters =>
      query.trim().isNotEmpty ||
      kind != OptionSetKindFilter.all ||
      status != OptionSetStatusFilter.all ||
      scope != OptionSetScopeFilter.all;

  String _kindLabel(UiStrings strings, OptionSetKindFilter value) =>
      switch (value) {
        OptionSetKindFilter.all => strings(PlatformAdminKeys.filterContentAll),
        OptionSetKindFilter.checklist => strings(
          PlatformAdminKeys.tabOptionSetsChecklist,
        ),
        OptionSetKindFilter.statuses => strings(
          PlatformAdminKeys.tabOptionSetsStatuses,
        ),
        OptionSetKindFilter.enums => strings(
          PlatformAdminKeys.tabOptionSetsEnums,
        ),
      };

  String _statusLabel(UiStrings strings, OptionSetStatusFilter value) =>
      switch (value) {
        OptionSetStatusFilter.all => strings(
          PlatformAdminKeys.filterContentAll,
        ),
        OptionSetStatusFilter.active => strings(
          PlatformAdminKeys.checklistStatusActive,
        ),
        OptionSetStatusFilter.draft => strings(
          PlatformAdminKeys.checklistStatusDraft,
        ),
        OptionSetStatusFilter.retired => strings(
          PlatformAdminKeys.checklistStatusRetired,
        ),
      };

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PtField(
                key: const Key('option-sets-search'),
                label: strings(CommonKeys.filterSearch),
                controller: searchController,
                hintText: strings(PlatformAdminKeys.filterOptionSetsSearch),
                onChanged: onQueryChanged,
              ),
            ),
            const SizedBox(width: 4),
            PtIconButton(
              key: const Key('option-sets-sort'),
              icon: sort == OptionSetSort.nameAsc
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              semanticLabel: strings(PlatformAdminKeys.auditSort),
              onPressed: onSortToggled,
            ),
            if (_hasFilters)
              PtIconButton(
                key: const Key('option-sets-clear-filters'),
                icon: Icons.filter_alt_off_outlined,
                semanticLabel: strings(PlatformAdminKeys.buttonClearFilters),
                onPressed: onClear,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: PtSegmented<OptionSetKindFilter>(
                key: const Key('option-sets-kind-filter'),
                values: OptionSetKindFilter.values,
                selected: kind,
                scrollable: true,
                labelOf: (value) => _kindLabel(strings, value),
                onChanged: onKindChanged,
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: PtSegmented<OptionSetStatusFilter>(
                key: const Key('option-sets-status-filter'),
                values: OptionSetStatusFilter.values,
                selected: status,
                scrollable: true,
                labelOf: (value) => _statusLabel(strings, value),
                onChanged: onStatusChanged,
              ),
            ),
            if (showScope)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: PtSegmented<OptionSetScopeFilter>(
                  key: const Key('option-sets-scope-filter'),
                  values: OptionSetScopeFilter.values,
                  selected: scope,
                  scrollable: true,
                  labelOf: (value) => optionSetScopeLabel(strings, value),
                  onChanged: onScopeChanged,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
