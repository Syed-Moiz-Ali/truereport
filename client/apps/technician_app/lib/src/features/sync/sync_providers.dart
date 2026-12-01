import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';

final allTechnicianConflictsProvider =
    FutureProvider.autoDispose<List<SyncConflictRecord>>((ref) {
      return ref.watch(offlineStoreProvider).openConflicts();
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
