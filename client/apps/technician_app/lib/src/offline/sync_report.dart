/// Outcome of one [SyncService.syncAll] drain, surfaced by the outbox UI.
class SyncReport {
  const SyncReport({
    required this.synced,
    required this.failed,
    required this.conflicts,
    this.rejected = 0,
    this.held = 0,
  });

  final int synced;
  final int failed;
  final int conflicts;

  /// JC-05: operations the server permanently rejected (retained for retry).
  final int rejected;

  /// JC-05: operations held because their locally created job has not
  /// reached the server yet.
  final int held;
}
