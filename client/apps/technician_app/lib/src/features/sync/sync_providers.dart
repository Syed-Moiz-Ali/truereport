import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:technician_app/src/features/sync/item_sync_state.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';

final allTechnicianConflictsProvider =
    FutureProvider.autoDispose<List<SyncConflictRecord>>((ref) {
      return ref.watch(offlineStoreProvider).openConflicts();
    });

/// Per-item sync badges for one job, reactive to the local outbox and the
/// open conflicts (never to the network).
final itemSyncStatesProvider = Provider.autoDispose
    .family<Map<String, ItemSyncState>, String>((ref, jobId) {
      final operations =
          ref.watch(pendingOperationsProvider).asData?.value ??
          const <SyncOperation>[];
      final conflicts =
          ref.watch(allTechnicianConflictsProvider).asData?.value ??
          const <SyncConflictRecord>[];
      return itemSyncStatesFor(
        jobId: jobId,
        operations: operations,
        conflicts: conflicts,
      );
    });

/// Job-id -> sync state for the bay job rows.
final jobSyncStatesProvider = Provider.autoDispose<Map<String, ItemSyncState>>((
  ref,
) {
  final operations =
      ref.watch(pendingOperationsProvider).asData?.value ??
      const <SyncOperation>[];
  final conflicts =
      ref.watch(allTechnicianConflictsProvider).asData?.value ??
      const <SyncConflictRecord>[];
  return jobSyncStatesFor(operations: operations, conflicts: conflicts);
});

/// Server-side open conflicts for a job (QD-4). Empty on any failure so the
/// conflicts screen keeps working offline from the local outbox.
final serverConflictsProvider = FutureProvider.autoDispose
    .family<List<ServerConflict>, String>((ref, jobId) async {
      try {
        return await ref.watch(technicianApiProvider).syncConflicts(jobId);
      } catch (_) {
        return const <ServerConflict>[];
      }
    });
