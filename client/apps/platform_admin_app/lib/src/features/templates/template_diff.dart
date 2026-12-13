import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';

/// One changed row in a template version diff (no raw ids in labels).
class TemplateDiffRow {
  const TemplateDiffRow(this.kind, this.change, this.label);

  /// `category` or `item`.
  final String kind;

  /// `added`, `removed`, `renamed` or `reordered`.
  final String change;

  final String label;
}

/// Added/removed/renamed/reordered counts plus the rows behind them.
class TemplateDiff {
  const TemplateDiff(this.rows);

  final List<TemplateDiffRow> rows;

  int countFor(String kind, String change) =>
      rows.where((r) => r.kind == kind && r.change == change).length;

  int get added => rows.where((r) => r.change == 'added').length;
  int get removed => rows.where((r) => r.change == 'removed').length;
  int get renamed => rows.where((r) => r.change == 'renamed').length;
  int get reordered => rows.where((r) => r.change == 'reordered').length;
  int get total => rows.length;
}

/// Diffs [pending] against the last [published] version (null = first publish).
///
/// Diff algorithm (FIX.4/IMP-09):
/// - categories keyed by `categoryId`: added/removed by presence, renamed
///   when name or code changed, reordered when `sortOrder` changed;
/// - items keyed by `itemVersionId` across all categories: added/removed by
///   presence, renamed when the label changed, reordered when `sortOrder`
///   or the owning category changed.
TemplateDiff computeTemplateDiff(
  PlatformTemplateVersion? published,
  PlatformTemplateVersion pending,
) {
  final rows = <TemplateDiffRow>[];

  final oldCats = <String, PlatformTemplateCategory>{
    for (final c in published?.categories ?? const <PlatformTemplateCategory>[])
      c.categoryId: c,
  };
  final newCatIds = <String>{};
  for (final cat in pending.categories) {
    newCatIds.add(cat.categoryId);
    final old = oldCats[cat.categoryId];
    final label = cat.name.trim().isNotEmpty ? cat.name : cat.categoryCode;
    if (old == null) {
      rows.add(TemplateDiffRow('category', 'added', label));
      continue;
    }
    if (old.name != cat.name || old.categoryCode != cat.categoryCode) {
      rows.add(TemplateDiffRow('category', 'renamed', label));
    }
    if (old.sortOrder != cat.sortOrder) {
      rows.add(TemplateDiffRow('category', 'reordered', label));
    }
  }
  for (final cat
      in published?.categories ?? const <PlatformTemplateCategory>[]) {
    if (!newCatIds.contains(cat.categoryId)) {
      final label = cat.name.trim().isNotEmpty ? cat.name : cat.categoryCode;
      rows.add(TemplateDiffRow('category', 'removed', label));
    }
  }

  final oldItems = <String, PlatformTemplateItem>{};
  if (published != null) {
    for (final cat in published.categories) {
      for (final item in cat.items) {
        oldItems[item.itemVersionId] = item;
      }
    }
  }
  final newItemIds = <String>{};
  for (final cat in pending.categories) {
    for (final item in cat.items) {
      newItemIds.add(item.itemVersionId);
      final old = oldItems[item.itemVersionId];
      final label = item.label.trim().isNotEmpty ? item.label : item.itemCode;
      if (old == null) {
        rows.add(TemplateDiffRow('item', 'added', label));
        continue;
      }
      if (old.label != item.label) {
        rows.add(TemplateDiffRow('item', 'renamed', label));
      }
      if (old.sortOrder != item.sortOrder ||
          old.categoryId != item.categoryId) {
        rows.add(TemplateDiffRow('item', 'reordered', label));
      }
    }
  }
  if (published != null) {
    for (final cat in published.categories) {
      for (final item in cat.items) {
        if (!newItemIds.contains(item.itemVersionId)) {
          final label = item.label.trim().isNotEmpty
              ? item.label
              : item.itemCode;
          rows.add(TemplateDiffRow('item', 'removed', label));
        }
      }
    }
  }
  return TemplateDiff(List<TemplateDiffRow>.unmodifiable(rows));
}

/// Reviewer diff section for a PENDING_APPROVAL version: counts plus one
/// labelled row per change, against the last published version.
class TemplateDiffSection extends ConsumerWidget {
  const TemplateDiffSection({
    super.key,
    required this.template,
    required this.pendingVersion,
  });

  final PlatformTemplateSummary template;
  final PlatformTemplateVersion pendingVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final publishedId = template.currentPublishedVersionId;
    final hasPublished =
        publishedId != null && publishedId != pendingVersion.id;

    final publishedAsync = hasPublished
        ? ref.watch(
            masterTemplateVersionProvider((
              templateId: template.id,
              versionId: publishedId,
            )),
          )
        : null;

    return PtSurface(
      key: const Key('template-diff-section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings(
              hasPublished
                  ? PlatformAdminKeys.approvalsDiffTitle
                  : PlatformAdminKeys.approvalsDiffFirst,
            ),
            style: type.cardTitle,
          ),
          const SizedBox(height: 8),
          if (hasPublished &&
              publishedAsync != null &&
              publishedAsync.isLoading)
            const PtSkeleton(height: 64)
          else if (hasPublished &&
              publishedAsync != null &&
              publishedAsync.hasError)
            Text(strings(CommonKeys.stateError), style: type.body)
          else ...[
            Builder(
              builder: (context) {
                final diff = computeTemplateDiff(
                  publishedAsync?.asData?.value,
                  pendingVersion,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      strings(
                        PlatformAdminKeys.approvalsDiffSummary,
                        <String, Object?>{
                          'added': '${diff.added}',
                          'removed': '${diff.removed}',
                          'renamed': '${diff.renamed}',
                          'reordered': '${diff.reordered}',
                        },
                      ),
                      style: type.meta,
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < diff.rows.length; i++) ...[
                      if (i > 0) const SizedBox(height: 6),
                      _DiffRow(
                        key: ValueKey<String>('template-diff-row-$i'),
                        row: diff.rows[i],
                        strings: strings,
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// One-line change counts for a pending template row in the index/inbox:
/// `3 added · 1 removed · …` against the last published version.
class PendingDiffSummary extends ConsumerWidget {
  const PendingDiffSummary({super.key, required this.template});

  final PlatformTemplateSummary template;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final pending = template.pendingApprovalVersion;
    if (pending == null) return const SizedBox.shrink();
    final pendingAsync = ref.watch(
      masterTemplateVersionProvider((
        templateId: template.id,
        versionId: pending.id,
      )),
    );
    final publishedId = template.currentPublishedVersionId;
    final publishedAsync = publishedId != null && publishedId != pending.id
        ? ref.watch(
            masterTemplateVersionProvider((
              templateId: template.id,
              versionId: publishedId,
            )),
          )
        : null;
    final type = context.ptType;
    final hasPublished = publishedId != null && publishedId != pending.id;
    if (pendingAsync.asData == null ||
        (hasPublished && publishedAsync?.asData?.value == null)) {
      return const PtSkeleton(height: 16, width: 180);
    }
    final diff = computeTemplateDiff(
      publishedAsync?.asData?.value,
      pendingAsync.asData!.value,
    );
    return Text(
      strings(PlatformAdminKeys.approvalsDiffSummary, <String, Object?>{
        'added': '${diff.added}',
        'removed': '${diff.removed}',
        'renamed': '${diff.renamed}',
        'reordered': '${diff.reordered}',
      }),
      key: const Key('template-pending-diff-summary'),
      style: type.meta,
    );
  }
}

class _DiffRow extends StatelessWidget {
  const _DiffRow({super.key, required this.row, required this.strings});

  final TemplateDiffRow row;
  final UiStrings strings;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final (label, tone) = switch (row.change) {
      'added' => (strings(PlatformAdminKeys.approvalsAdded), PtTone.success),
      'removed' => (strings(PlatformAdminKeys.approvalsRemoved), PtTone.danger),
      'renamed' => (
        strings(PlatformAdminKeys.approvalsRenamed),
        PtTone.warning,
      ),
      _ => (strings(PlatformAdminKeys.approvalsReordered), PtTone.info),
    };
    return Row(
      children: [
        PtPill(label: label, tone: tone, showDot: false),
        const SizedBox(width: 10),
        Expanded(child: Text(row.label, style: type.body)),
      ],
    );
  }
}
