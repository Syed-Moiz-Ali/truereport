import 'package:auth/auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:technician_app/src/offline/offline_scope.dart';
import 'package:technician_app/src/offline/offline_store.dart';

// M1-11 offline-scope wiring, split out of technician_providers.dart to stay
// under the 400-line hygiene cap (re-exported there, so importers are
// unchanged).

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
