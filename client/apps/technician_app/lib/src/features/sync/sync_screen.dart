import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/features/sync/sync_view.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Pit Lane outbox screen for `/sync`.
class TechnicianSyncPage extends ConsumerStatefulWidget {
  const TechnicianSyncPage({super.key});

  @override
  ConsumerState<TechnicianSyncPage> createState() => _TechnicianSyncPageState();
}

class _TechnicianSyncPageState extends ConsumerState<TechnicianSyncPage> {
  bool _replaying = false;

  Future<void> _replay() async {
    if (_replaying) return;
    final t = UiStrings.of(context);
    setState(() => _replaying = true);
    final report = await ref.read(syncServiceProvider).syncAll();
    ref.invalidate(syncQueueStatusProvider);
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(allTechnicianConflictsProvider);
    ref.invalidate(technicianJobPageProvider);
    if (!mounted) {
      return;
    }
    setState(() => _replaying = false);
    final message = report.conflicts > 0
        ? syncConflictCountLabel(t, report.conflicts)
        : t(TechnicianKeys.technicianSyncApplied, {'count': report.synced});
    showAppSnackBar(context, message: message);
  }

  Future<void> _retryOperation(SyncOperation operation) async {
    await ref.read(offlineStoreProvider).setOperationState(
          operation.id,
          'PENDING',
          error: null,
        );
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(syncQueueStatusProvider);
    if (!mounted) return;
    final online = ref.read(connectivityProvider).value ?? true;
    if (online) {
      await _replay();
    }
  }

  void _reload() {
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(allTechnicianConflictsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final localizations = MaterialLocalizations.of(context);
    final operationsAsync = ref.watch(pendingOperationsProvider);
    final conflictsAsync = ref.watch(allTechnicianConflictsProvider);
    final online = ref.watch(connectivityProvider).value ?? true;
    final session = ref.watch(authControllerProvider).value;
    final workshopName = session?.user.displayName.trim() ?? '';

    final operations = operationsAsync.asData?.value ?? const <SyncOperation>[];
    final conflicts =
        conflictsAsync.asData?.value ?? const <SyncConflictRecord>[];
    final total = operations.length;
    final failedCount = operations.where((o) => o.state == 'FAILED').length;

    final oldest = operations.isEmpty
        ? null
        : operations
              .map((value) => value.createdAt)
              .reduce((a, b) => a.isBefore(b) ? a : b);
    final canSync = online && total > 0 && !_replaying;

    final (String statusLabel, PitTone statusTone) = !online
        ? (t(TechnicianKeys.technicianSyncOffline), PitTone.warning)
        : failedCount > 0
        ? (t(TechnicianKeys.technicianSyncStateFailed), PitTone.danger)
        : total > 0
        ? (t(TechnicianKeys.technicianSyncStateWaiting), PitTone.warning)
        : (t(TechnicianKeys.technicianSyncOnline), PitTone.success);

    final groupedOps = _group(operations);
    final groups = <SyncJobGroupData>[];
    for (final bucket in groupedOps) {
      final job = ref
          .watch(technicianJobSummaryProvider(bucket.jobId))
          .asData
          ?.value;
      final checklist = ref
          .watch(technicianChecklistProvider(bucket.jobId))
          .asData
          ?.value;
      final itemLabels = <String, String>{
        if (checklist != null)
          for (final item in checklist.items)
            item.itemCode: item.labelFor(language),
      };
      final identity = resolveHumanJobIdentity(
        job: job,
        payload: bucket.operations.first.payload,
      );
      groups.add(
        SyncJobGroupData(
          vehicle: identity.vehicle,
          plate: identity.plate,
          countLabel: syncChangeCountLabel(t, bucket.operations.length),
          operations: [
            for (final op in bucket.operations)
              _buildRow(op, itemLabels, t, localizations),
          ],
        ),
      );
    }

    final subtitle = total == 0 && workshopName.isNotEmpty
        ? workshopName
        : t(TechnicianKeys.technicianSyncChangesOnPhone, {'count': total});

    return SyncView(
      title: t(TechnicianKeys.technicianSyncTitle),
      subtitle: subtitle,
      backTooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onBack: () => Navigator.of(context).maybePop(),
      loading:
          (operationsAsync.isLoading && !operationsAsync.hasValue) ||
          (conflictsAsync.isLoading && !conflictsAsync.hasValue),
      hasError: operationsAsync.hasError,
      errorTitle: t(TechnicianKeys.error),
      errorBody: t(TechnicianKeys.genericError),
      retryLabel: t(TechnicianKeys.retryAction),
      onRetryLoad: _reload,
      totalCount: total,
      waitingLabel: t(TechnicianKeys.technicianSyncWaiting),
      oldestLabel: oldest == null
          ? null
          : t(TechnicianKeys.technicianSyncOldest, {
              'time': syncOldestLabel(localizations, oldest, DateTime.now()),
            }),
      syncStatusLabel: statusLabel,
      syncStatusTone: statusTone,
      syncNowLabel: t(TechnicianKeys.technicianSyncNow),
      canSync: canSync,
      syncing: _replaying,
      onSyncNow: _replay,
      conflictsCount: conflicts.length,
      conflictsMessage: syncConflictsBannerLabel(
        t,
        conflictCount: conflicts.length,
        jobCount: conflicts.map((c) => c.jobId).toSet().length,
      ),
      reviewLabel: t(TechnicianKeys.technicianSyncReview),
      onReviewConflicts: conflicts.isEmpty
          ? null
          : () => _openConflict(conflicts.first),
      groups: groups,
      allClearMessage: t(TechnicianKeys.technicianSyncAllClear),
      backLabel: t(TechnicianKeys.commonBack),
      openItemLabel: t(TechnicianKeys.technicianSyncFailedOpen),
      retryItemLabel: t(TechnicianKeys.technicianSyncFailedRetry),
      offlineMessage: online ? null : t(TechnicianKeys.technicianSyncSavedHint),
    );
  }

  SyncOperationRowData _buildRow(
    SyncOperation operation,
    Map<String, String> itemLabels,
    UiStrings t,
    MaterialLocalizations localizations,
  ) {
    final failed = operation.state == 'FAILED';
    final itemCode =
        (operation.payload['itemCode'] ?? operation.payload['itemId'] ?? '')
            .toString()
            .trim();
    final itemLabel = itemCode.isEmpty ? null : itemLabels[itemCode];
    final (stateLabel, stateTone) = syncOperationState(t, operation.state);

    return SyncOperationRowData(
      id: operation.id,
      icon: syncOperationIcon(operation.type),
      typeLabel: syncOperationTitle(t, operation.type),
      itemLabel: itemLabel,
      timeLabel: syncClockLabel(localizations, operation.createdAt),
      stateLabel: stateLabel,
      stateTone: stateTone,
      failed: failed,
      failedReason: failed ? t(TechnicianKeys.technicianSyncFailedBody) : null,
      onOpenItem: failed && itemCode.isNotEmpty
          ? () => context.push(
              '/jobs/${operation.jobId}/items/${Uri.encodeComponent(itemCode)}',
            )
          : null,
      onRetry: failed ? () => _retryOperation(operation) : null,
    );
  }

  Future<void> _openConflict(SyncConflictRecord conflict) async {
    await context.push('/sync/conflicts/${Uri.encodeComponent(conflict.id)}');
    if (!mounted) return;
    ref.invalidate(allTechnicianConflictsProvider);
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(syncQueueStatusProvider);
  }

  List<_JobGroupData> _group(List<SyncOperation> operations) {
    final order = <String>[];
    final buckets = <String, List<SyncOperation>>{};
    for (final operation in operations) {
      (buckets[operation.jobId] ??= []).add(operation);
      if (!order.contains(operation.jobId)) {
        order.add(operation.jobId);
      }
    }
    return [
      for (final jobId in order)
        _JobGroupData(jobId: jobId, operations: buckets[jobId]!),
    ];
  }
}

class _JobGroupData {
  const _JobGroupData({required this.jobId, required this.operations});

  final String jobId;
  final List<SyncOperation> operations;
}
