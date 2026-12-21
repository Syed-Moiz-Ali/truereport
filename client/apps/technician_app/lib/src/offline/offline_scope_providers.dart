import 'package:auth/auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_scope.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/storage_lifecycle.dart';

// M1-11 offline-scope wiring plus the T-05 storage providers, split out of
// technician_providers.dart to stay under the 400-line hygiene cap
// (re-exported there, so importers are unchanged).

final offlineStoreProvider = Provider<OfflineStore>((ref) {
  final store = DriftOfflineStore();
  ref.onDispose(store.close);
  // M1-11: keep the store bound to the signed-in (org, workshop, user) and
  // wipe account data on an account change. A mere branch switch rebinds
  // only; the unsynced queue of a previous assignment is retained.
  ref.listen(
    authControllerProvider,
    (_, next) => store.bindScope(OfflineScope.fromSession(next.value)),
    fireImmediately: true,
  );
  return store;
});

/// M1-11: what sign-out clears in the offline store. Account data goes; the
/// unsynced queue stays for management-controlled recovery (decision
/// 2026-12-16). Wired into the shared auth hook by [technicianAppScope].
final technicianSignOutCleanupProvider = Provider<Future<void> Function()>(
  (ref) =>
      () => ref.read(offlineStoreProvider).clearAccountData(),
);

/// The latest locally kept vehicle-cover capture (TCH-03/REC-11): non-null
/// while it waits to upload (or was permanently refused), null once the
/// server has it. The gate and the board badge read this.
final vehicleCoverLocalProvider = FutureProvider.autoDispose
    .family<LocalEvidence?, String>((ref, jobId) {
      return ref.watch(offlineStoreProvider).vehicleCover(jobId);
    });

final syncQueueStatusProvider = FutureProvider.autoDispose<SyncQueueStatus>((
  ref,
) {
  return ref.watch(offlineStoreProvider).syncQueueStatus();
});

/// T-05: quota enforcement, synced-artifact eviction and post-confirm
/// cleanup over the same offline store.
final storageLifecycleProvider = Provider<StorageLifecycle>((ref) {
  return StorageLifecycle(ref.watch(offlineStoreProvider));
});

/// Current storage usage for the low-storage indicator. Watches the queue
/// status so any screen that refreshes the queue re-measures storage too.
final storageUsageProvider = FutureProvider.autoDispose<StorageUsage>((ref) {
  ref.watch(syncQueueStatusProvider);
  return ref.watch(storageLifecycleProvider).readUsage();
});
