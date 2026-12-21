import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/features/sync/sync_ops_row.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/features/sync/sync_sections.dart';
import 'package:technician_app/src/features/sync/sync_header.dart';
import 'package:technician_app/src/features/sync/sync_status_strip.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_providers.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Torque outbox screen for `/sync` (T6): status strip, conflicts,
/// failed uploads with retry, queued operations, and the pinned
/// "Sync now" primary (also pull-to-refresh). Identity on every row
/// is the served vehicle/plate/item label — never an internal id.
class TechnicianSyncPage extends ConsumerStatefulWidget {
  const TechnicianSyncPage({super.key});

  static const double contentMaxWidth = syncContentMaxWidth;

  @override
  ConsumerState<TechnicianSyncPage> createState() => _TechnicianSyncPageState();
}

class _TechnicianSyncPageState extends ConsumerState<TechnicianSyncPage> {
  bool _replaying = false;
  int? _syncedCount;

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
    setState(() {
      _replaying = false;
      _syncedCount = report.synced;
    });
    final message = report.conflicts > 0
        ? syncConflictCountLabel(t, report.conflicts)
        : syncAppliedLabel(t, report.synced);
    showAppSnackBar(context, message: message);
  }

  Future<void> _retryOperation(SyncOperation operation) async {
    await ref
        .read(offlineStoreProvider)
        .setOperationState(operation.id, 'PENDING', error: null);
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(syncQueueStatusProvider);
    if (!mounted) return;
    final online = ref.read(connectivityProvider).value ?? true;
    if (online) {
      await _replay();
    }
  }

  Future<void> _retryAllFailed(List<SyncOperation> failed) async {
    final store = ref.read(offlineStoreProvider);
    for (final operation in failed) {
      await store.setOperationState(operation.id, 'PENDING', error: null);
    }
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(syncQueueStatusProvider);
    if (!mounted) return;
    final online = ref.read(connectivityProvider).value ?? true;
    if (online) {
      await _replay();
    }
  }

  /// Cancel is offered only for queued evidence: deleting the local
  /// blob + operation is exactly what the engine supports. Assessment
  /// operations have no safe revert, so they are never cancellable.
  Future<void> _cancelEvidence(SyncOperation operation) async {
    final evidenceId = (operation.payload['evidenceId'] ?? '').toString();
    if (evidenceId.isEmpty) {
      return;
    }
    await ref.read(offlineStoreProvider).deleteLocalEvidence(evidenceId);
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(syncQueueStatusProvider);
    ref.invalidate(technicianEvidenceListProvider);
  }

  void _reload() {
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(allTechnicianConflictsProvider);
    ref.invalidate(syncQueueStatusProvider);
  }

  void _openItem(String jobId, String itemCode) {
    context.push('/jobs/$jobId/items/${Uri.encodeComponent(itemCode)}');
  }

  Future<void> _openConflict(SyncConflictRecord conflict) async {
    await context.push('/sync/conflicts/${Uri.encodeComponent(conflict.id)}');
    if (!mounted) return;
    ref.invalidate(allTechnicianConflictsProvider);
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(syncQueueStatusProvider);
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final localizations = MaterialLocalizations.of(context);
    final operationsAsync = ref.watch(pendingOperationsProvider);
    final conflictsAsync = ref.watch(allTechnicianConflictsProvider);
    final online = ref.watch(connectivityProvider).value ?? true;
    final queueStatus = ref.watch(syncQueueStatusProvider).asData?.value;
    final localJobs =
        ref.watch(localJobsProvider).asData?.value ?? const <LocalJob>[];
    final unsyncedLocalIds = <String>{
      for (final job in localJobs)
        if (!job.isSynced) job.localId,
    };

    final operations = operationsAsync.asData?.value ?? const <SyncOperation>[];
    final conflicts =
        conflictsAsync.asData?.value ?? const <SyncConflictRecord>[];
    final failedOps = operations
        .where((op) => op.state == 'FAILED')
        .toList(growable: false);
    // REJECTED creates are retained for the bay retry flow, never shown as
    // ordinary queued rows (their per-row retry would bypass JC-05's re-queue).
    final queuedOps = operations
        .where(
          (op) =>
              op.state != 'FAILED' &&
              op.state != 'CONFLICT' &&
              op.state != 'REJECTED',
        )
        .toList(growable: false);
    final heldOps = operations
        .where(
          (op) =>
              op.type != 'job_create' && unsyncedLocalIds.contains(op.jobId),
        )
        .length;
    final canSync =
        online && (failedOps.isNotEmpty || queuedOps.isNotEmpty) && !_replaying;
    final loading =
        (operationsAsync.isLoading && !operationsAsync.hasValue) ||
        (conflictsAsync.isLoading && !conflictsAsync.hasValue);

    // Served identity per job (vehicle/plate/reference + item labels).
    final jobIds = <String>{
      for (final op in operations) op.jobId,
      for (final conflict in conflicts) conflict.jobId,
    };
    final identities =
        <String, ({String vehicle, String plate, String reference})>{};
    final itemLabelsByJob = <String, Map<String, String>>{};
    for (final jobId in jobIds) {
      final job = ref.watch(technicianJobSummaryProvider(jobId)).asData?.value;
      final checklist = ref
          .watch(technicianChecklistProvider(jobId))
          .asData
          ?.value;
      identities[jobId] = resolveHumanJobIdentity(job: job);
      itemLabelsByJob[jobId] = <String, String>{
        if (checklist != null)
          for (final item in checklist.items)
            item.itemCode: item.labelFor(language),
      };
    }

    String identitySubtitle(String jobId, String itemCode) {
      final identity = identities[jobId];
      final itemLabel = (itemLabelsByJob[jobId]?[itemCode] ?? '').trim();
      final parts = <String>[
        if (identity != null && identity.vehicle.trim().isNotEmpty)
          identity.vehicle.trim(),
        if (itemLabel.isNotEmpty) itemLabel,
      ];
      return parts.join(' · ');
    }

    final conflictRows = <SyncConflictRowData>[
      for (final conflict in conflicts)
        SyncConflictRowData(
          id: conflict.id,
          vehicle: identities[conflict.jobId]?.vehicle ?? '',
          subtitle: [
            if ((identities[conflict.jobId]?.plate ?? '').trim().isNotEmpty)
              identities[conflict.jobId]!.plate.trim(),
            if ((itemLabelsByJob[conflict.jobId]?[conflict.itemCode] ?? '')
                .trim()
                .isNotEmpty)
              itemLabelsByJob[conflict.jobId]![conflict.itemCode]!.trim(),
          ].join(' · '),
          metaLabel: syncOldestLabel(
            localizations,
            conflict.createdAt,
            DateTime.now(),
          ),
          onTap: () => _openConflict(conflict),
        ),
    ];

    SyncOpRowData buildRow(SyncOperation op, {required bool failed}) {
      final itemCode = (op.payload['itemCode'] ?? op.payload['itemId'] ?? '')
          .toString()
          .trim();
      final (stateLabel, stateTone) = syncOperationState(t, op.state);
      final isEvidence =
          op.type.replaceAll('_clean', '') == 'evidence' ||
          op.type == 'vehicle_cover';
      final evidenceId = (op.payload['evidenceId'] ?? '').toString().trim();
      final canCancel = !failed && isEvidence && evidenceId.isNotEmpty;
      return SyncOpRowData(
        id: op.id,
        icon: syncOperationIcon(op.type),
        title: syncOperationTitle(t, op.type),
        subtitle: identitySubtitle(op.jobId, itemCode),
        stateLabel: stateLabel,
        stateTone: stateTone,
        metaLabel: failed ? null : syncClockLabel(localizations, op.createdAt),
        failedReason: failed
            ? t(TechnicianKeys.technicianSyncFailedBody)
            : null,
        onTap: itemCode.isEmpty ? null : () => _openItem(op.jobId, itemCode),
        onRetry: failed ? () => _retryOperation(op) : null,
        retryLabel: failed ? t(TechnicianKeys.technicianSyncFailedRetry) : null,
        onCancel: canCancel ? () => _cancelEvidence(op) : null,
        cancelTooltip: canCancel
            ? t(TechnicianKeys.technicianEvidenceCancel)
            : null,
      );
    }

    final failedRows = [for (final op in failedOps) buildRow(op, failed: true)];
    final queuedRows = [
      for (final op in queuedOps) buildRow(op, failed: false),
    ];
    final allSynced =
        conflicts.isEmpty && failedOps.isEmpty && queuedOps.isEmpty;
    // A conflicts-load failure must never masquerade as "0 conflicts".
    final loadFailed =
        (operationsAsync.hasError && !operationsAsync.hasValue) ||
        (conflictsAsync.hasError && !conflictsAsync.hasValue);
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;

    final header = SyncHeader(onBack: () => Navigator.of(context).maybePop());

    final Widget body;
    if (loading) {
      body = const SingleChildScrollView(
        padding: EdgeInsets.all(TorqueTokens.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TorqueSkeleton(height: 88),
            SizedBox(height: TorqueTokens.s16),
            TorqueSkeleton(height: 64),
            SizedBox(height: TorqueTokens.s8),
            TorqueSkeleton(height: 64),
            SizedBox(height: TorqueTokens.s8),
            TorqueSkeleton(height: 64),
          ],
        ),
      );
    } else if (loadFailed) {
      body = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: TorqueError(
            message: t(TechnicianKeys.genericError),
            retryLabel: t(TechnicianKeys.retryAction),
            onRetry: _reload,
          ),
        ),
      );
    } else {
      body = RefreshIndicator(
        color: TorquePalette.accent,
        onRefresh: () async {
          if (online) {
            await _replay();
          } else {
            _reload();
          }
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsetsDirectional.fromSTEB(
            hPad,
            TorqueTokens.s16,
            hPad,
            TorqueTokens.s24,
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: syncContentMaxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!online) ...[
                    TorqueBanner(
                      key: const Key('sync-offline-banner'),
                      message: t(TechnicianKeys.technicianSyncConnectToSync),
                      tone: TorqueBannerTone.signal,
                    ),
                    const SizedBox(height: TorqueTokens.s12),
                  ],
                  SyncStatusStrip(
                    queued: queuedOps.length,
                    failed: failedOps.length,
                    conflicts: conflicts.length,
                    rejected: queueStatus?.rejected ?? 0,
                    held: heldOps,
                  ),
                  const SizedBox(height: TorqueTokens.s24),
                  if (allSynced)
                    SyncAllSyncedPanel(syncedCount: _syncedCount)
                  else ...[
                    SyncConflictsSection(rows: conflictRows),
                    if (conflictRows.isNotEmpty)
                      const SizedBox(height: TorqueTokens.s24),
                    SyncFailedSection(
                      rows: failedRows,
                      onRetryAll: () => _retryAllFailed(failedOps),
                    ),
                    if (failedRows.isNotEmpty)
                      const SizedBox(height: TorqueTokens.s24),
                    SyncQueuedSection(rows: queuedRows),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: Column(
        children: [
          header,
          Expanded(child: body),
          Container(
            decoration: const BoxDecoration(
              color: TorquePalette.surface,
              border: Border(top: BorderSide(color: TorquePalette.border)),
            ),
            padding: EdgeInsetsDirectional.fromSTEB(
              hPad,
              TorqueTokens.s8,
              hPad,
              TorqueTokens.s8,
            ),
            child: SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: syncContentMaxWidth,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TorqueButton(
                        key: const Key('sync-now-button'),
                        label: t(TechnicianKeys.technicianSyncNow),
                        expand: true,
                        loading: _replaying,
                        onPressed: canSync ? _replay : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
