import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/queue/queue_model.dart';
import 'package:technician_app/src/features/sync/item_sync_badge.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_save_bar.dart';
import 'item_sheet_form.dart';
import 'item_sheet_frame.dart';

const _blank = '';

/// Transparent modal route page for `/jobs/:id/items/:itemCode`.
///
/// Renders [TechnicianItemPage] as a sheet over the dimmed job board
/// from the previous route. On a cold deep link where popping is not
/// possible, closing navigates back to `/jobs/:id`.
class ItemSheetPage extends StatelessWidget {
  const ItemSheetPage({required this.jobId, required this.itemCode, super.key});

  final String jobId;
  final String itemCode;

  void _close(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/jobs/${Uri.encodeComponent(jobId)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return TechnicianItemPage(
      jobId: jobId,
      itemCode: itemCode,
      onClose: () => _close(context),
    );
  }
}

/// Router-facing item page (T4): watches the checklist and renders
/// loading / error / not-found frames, or the assessment form.
/// Signature preserved for the no-touch router.
class TechnicianItemPage extends ConsumerWidget {
  const TechnicianItemPage({
    required this.jobId,
    required this.itemCode,
    this.onClose,
    super.key,
  });

  final String jobId;
  final String itemCode;
  final VoidCallback? onClose;

  void _close(BuildContext context) {
    if (onClose != null) {
      onClose!();
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/jobs/${Uri.encodeComponent(jobId)}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final checklistAsync = ref.watch(technicianChecklistProvider(jobId));
    void handleClose() => _close(context);
    Widget closeFooter() => ItemSaveBar(
      readOnly: true,
      primaryLabel: t(TechnicianKeys.technicianItemClose),
      onPrimary: handleClose,
      canSave: true,
    );

    if (checklistAsync.isLoading && !checklistAsync.hasError) {
      return ItemSheetFrame(
        eyebrow: _blank,
        title: _blank,
        onClose: handleClose,
        footer: closeFooter(),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TorqueSkeleton(height: 24),
            SizedBox(height: 12),
            TorqueSkeleton(height: 72),
            SizedBox(height: 12),
            TorqueSkeleton(height: 72),
          ],
        ),
      );
    }

    if (checklistAsync.hasError && !checklistAsync.hasValue) {
      return ItemSheetFrame(
        eyebrow: '',
        title: t(TechnicianKeys.error),
        onClose: handleClose,
        footer: closeFooter(),
        child: TorqueError(
          message: t(TechnicianKeys.technicianItemLoadFailed),
          retryLabel: t(TechnicianKeys.retryAction),
          onRetry: () => ref.invalidate(technicianChecklistProvider(jobId)),
        ),
      );
    }

    final checklist = checklistAsync.value;
    final item = checklist?.item(itemCode);
    if (checklist == null || item == null) {
      return ItemSheetFrame(
        eyebrow: '',
        title: t(TechnicianKeys.technicianItemNotFoundTitle),
        onClose: handleClose,
        footer: closeFooter(),
        child: TorqueEmpty(
          icon: Icons.search_off_outlined,
          title: t(TechnicianKeys.technicianItemNotFoundTitle),
          message: t(TechnicianKeys.technicianItemNotFound),
        ),
      );
    }

    final ordered = _orderedItems(checklist);
    final index = ordered.indexWhere((v) => v.itemCode == item.itemCode);
    final next = (index >= 0 && index < ordered.length - 1)
        ? ordered[index + 1]
        : null;
    final syncState = ref.watch(itemSyncStatesProvider(jobId))[item.itemCode];

    return ItemSheetForm(
      key: ValueKey('$jobId-${item.itemCode}-${item.assessment?.version ?? 0}'),
      jobId: jobId,
      item: item,
      syncBadge: syncState == null ? null : ItemSyncBadge(state: syncState),
      readOnly: verbFor(checklist.job) == QueueVerb.view,
      eyebrow: _eyebrow(
        checklist,
        item,
        Localizations.localeOf(context).languageCode,
        t,
      ),
      nextItemCode: next?.itemCode,
      progressValue: checklist.total == 0
          ? 0
          : ((index < 0 ? item.sortOrder : index + 1) / checklist.total),
      onClose: handleClose,
    );
  }

  String _eyebrow(
    Checklist checklist,
    ChecklistItem item,
    String language,
    UiStrings t,
  ) {
    final category = checklist.categories.firstWhere(
      (value) => value.code == item.categoryCode,
      orElse: () => Category(
        code: item.categoryCode,
        nameEn: item.categoryCode,
        nameAr: item.categoryCode,
        iconCode: null,
        sortOrder: 0,
      ),
    );
    return '${t(TechnicianKeys.technicianSessionItemOf, {'number': item.sortOrder, 'total': checklist.total}).toUpperCase()} · ${category.nameFor(language)}';
  }

  List<ChecklistItem> _orderedItems(Checklist checklist) {
    final categories = [...checklist.categories]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return <ChecklistItem>[
      for (final category in categories)
        ...[...checklist.itemsForCategory(category.code)]
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
    ];
  }
}
