import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../ui/pt_primitives.dart';
import 'option_sets_logic.dart';

/// Search, kind/status filters and sort of the Inspection Options listing.
///
/// Scope filtering waits for tenant-owned sets (O5) - there is no scope
/// field in today's DTO, so none is invented here.
class OptionSetsFilterBar extends StatelessWidget {
  const OptionSetsFilterBar({
    super.key,
    required this.query,
    required this.kind,
    required this.status,
    required this.sort,
    required this.searchController,
    required this.onQueryChanged,
    required this.onKindChanged,
    required this.onStatusChanged,
    required this.onSortToggled,
    required this.onClear,
  });

  final String query;
  final OptionSetKindFilter kind;
  final OptionSetStatusFilter status;
  final OptionSetSort sort;
  final TextEditingController searchController;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<OptionSetKindFilter> onKindChanged;
  final ValueChanged<OptionSetStatusFilter> onStatusChanged;
  final VoidCallback onSortToggled;
  final VoidCallback onClear;

  bool get _hasFilters =>
      query.trim().isNotEmpty ||
      kind != OptionSetKindFilter.all ||
      status != OptionSetStatusFilter.all;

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
          ],
        ),
      ],
    );
  }
}
