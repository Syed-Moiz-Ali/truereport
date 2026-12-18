import 'package:flutter/material.dart';

import '../../ui/pt_primitives.dart';

/// One step chip on the field-issue banner.
@immutable
class ItemDraftIssueChip {
  const ItemDraftIssueChip({
    required this.slug,
    required this.label,
    required this.count,
  });

  final String slug;
  final String label;
  final int count;
}

/// C3-03 assembled-save feedback, shared by the item editor and its shots:
///
/// * conflict: the draft changed elsewhere (409 VERSION_CONFLICT) - the only
///   safe action is reloading before saving again;
/// * issues: server field issues (422 ITEM_DRAFT_INVALID) grouped per step,
///   each chip jumping to the step that owns them.
class ItemDraftSaveBanners extends StatelessWidget {
  const ItemDraftSaveBanners({
    super.key,
    this.conflict = false,
    this.issueChips = const <ItemDraftIssueChip>[],
    required this.conflictMessage,
    required this.reloadLabel,
    required this.issuesMessage,
    this.onReload,
    this.onIssueChip,
  });

  final bool conflict;
  final List<ItemDraftIssueChip> issueChips;
  final String conflictMessage;
  final String reloadLabel;
  final String issuesMessage;
  final VoidCallback? onReload;
  final ValueChanged<String>? onIssueChip;

  @override
  Widget build(BuildContext context) {
    if (!conflict && issueChips.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (conflict)
          PtBanner(
            key: const Key('item-edit-conflict-banner'),
            tone: PtTone.danger,
            message: conflictMessage,
            action: PtButton(
              key: const Key('item-edit-conflict-refresh'),
              label: reloadLabel,
              variant: PtButtonVariant.tonal,
              onPressed: onReload,
            ),
          ),
        if (conflict && issueChips.isNotEmpty) const SizedBox(height: 8),
        if (issueChips.isNotEmpty)
          PtBanner(
            key: const Key('item-edit-field-issues'),
            tone: PtTone.warning,
            message: issuesMessage,
            action: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                for (final chip in issueChips)
                  PtButton(
                    key: Key('item-edit-issue-step-${chip.slug}'),
                    label: '${chip.label} (${chip.count})',
                    variant: PtButtonVariant.tonal,
                    onPressed: onIssueChip == null
                        ? null
                        : () => onIssueChip!(chip.slug),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
