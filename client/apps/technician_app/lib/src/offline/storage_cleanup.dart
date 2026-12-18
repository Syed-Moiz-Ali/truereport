part of 'storage_lifecycle.dart';

// T-05 post-confirm cleanup and the startup orphan sweep, split out of
// storage_lifecycle.dart to keep that file under the 400-line hygiene cap.
// Same library: the private scope/SQL helpers are shared, not duplicated.

extension StorageCleanup on StorageLifecycle {
  Future<bool> _isJobSettled(String jobId) async {
    final ops = await _count(
      'SELECT COUNT(*) AS c FROM sync_operations WHERE job_id = ?$_scopeAnd',
      [jobId, ..._scopeArgs],
    );
    if (ops > 0) return false;
    final conflicts = await _count(
      'SELECT COUNT(*) AS c FROM sync_conflicts '
      'WHERE state = ? AND job_id = ?$_scopeAnd',
      ['OPEN', jobId, ..._scopeArgs],
    );
    if (conflicts > 0) return false;
    final localJobs = await _count(
      'SELECT COUNT(*) AS c FROM offline_jobs WHERE state != ? AND (local_id = ? OR server_job_id = ?)$_scopeAnd',
      ['SYNCED', jobId, jobId, ..._scopeArgs],
    );
    return localJobs == 0;
  }

  /// Post-confirm cleanup: after every queued operation of [jobId] has been
  /// accepted by the server (and nothing is conflicted or held), drops the
  /// job's local evidence blobs and derived artifacts. The cached checklist
  /// (`clean_checklist:<jobId>`) is the report snapshot kept for offline
  /// viewing and is never deleted here; the queue, assessments, local job
  /// rows and open conflicts are untouched.
  Future<StorageCleanupResult> cleanupSyncedJob(String jobId) async {
    if (!await _isJobSettled(jobId)) {
      return StorageCleanupResult(jobId: jobId, keptBecausePending: true);
    }
    var removed = 0;
    var freed = 0;
    await store.db.transaction(() async {
      freed += await _sumBytes(
        'SELECT COALESCE(SUM(LENGTH(bytes)), 0) AS size FROM evidence_blobs '
        "WHERE job_id = ? AND state = 'RECEIVED'$_scopeAnd",
        [jobId, ..._scopeArgs],
      );
      freed += await _sumBytes(
        'SELECT COALESCE(SUM(LENGTH(bytes)), 0) AS size FROM guide_blobs '
        'WHERE job_id = ?$_scopeAnd',
        [jobId, ..._scopeArgs],
      );
      freed += await _sumBytes(
        'SELECT COALESCE(SUM(LENGTH(value)), 0) AS size FROM local_store '
        'WHERE key LIKE ?$_scopeAnd',
        ['clean_evidence:$jobId:%', ..._scopeArgs],
      );
      // Delete order: derived cache rows first, the evidence blob rows last.
      // The blob row IS the file in this build, so every DELETE removes the
      // payload and its bookkeeping atomically; a future file-backed store
      // deletes the file first and the startup orphan sweep reconciles any
      // row left behind by a crash in between.
      removed += await _delete(
        'DELETE FROM local_store WHERE key LIKE ?$_scopeAnd',
        ['clean_evidence:$jobId:%', ..._scopeArgs],
      );
      removed += await _delete(
        'DELETE FROM guide_blobs WHERE job_id = ?$_scopeAnd',
        [jobId, ..._scopeArgs],
      );
      removed += await _delete(
        'DELETE FROM evidence_blobs WHERE job_id = ? AND state = ?$_scopeAnd',
        [jobId, 'RECEIVED', ..._scopeArgs],
      );
      if (removed > 0) {
        await _bumpMeta('storage_cleaned_artifacts', removed);
        await _putMeta(
          'storage_last_cleanup_at',
          _now().toUtc().toIso8601String(),
        );
      }
    });
    return StorageCleanupResult(
      jobId: jobId,
      removedArtifacts: removed,
      freedBytes: freed,
    );
  }

  /// Cleans every job in the active scope whose queue is settled and that
  /// still holds local artifacts (called after a sync drain). Idempotent.
  Future<int> cleanupSettledJobs() async {
    final rows = await store.db
        .customSelect(
          'SELECT DISTINCT job_id FROM evidence_blobs '
          'WHERE state = ?$_scopeAnd',
          variables: _rawVariables(['RECEIVED', ..._scopeArgs]),
        )
        .get();
    var removed = 0;
    for (final row in rows) {
      final result = await cleanupSyncedJob(row.data['job_id'] as String);
      removed += result.removedArtifacts;
    }
    return removed;
  }

  /// Startup orphan sweep: removes artifacts no queue row or cache can
  /// reach any more (a crash between a file delete and its row update, or
  /// between a row write and its queue entry). Device-wide on purpose, like
  /// the store's open-time cleanup, and it never touches queued or
  /// server-unconfirmed evidence.
  Future<int> sweepOrphanedArtifacts() async {
    var removed = 0;
    await store.db.transaction(() async {
      removed += await _delete(
        "DELETE FROM evidence_blobs WHERE state != 'RECEIVED' AND NOT EXISTS("
        "SELECT 1 FROM sync_operations WHERE sync_operations.id = 'evidence-' || evidence_blobs.evidence_id)",
        const <Object?>[],
      );
      removed += await _delete(
        'DELETE FROM guide_blobs WHERE NOT EXISTS('
        'SELECT 1 FROM sync_operations WHERE job_id = guide_blobs.job_id) '
        'AND NOT EXISTS(SELECT 1 FROM local_store '
        "WHERE key = 'clean_checklist:' || guide_blobs.job_id)",
        const <Object?>[],
      );
    });
    return removed;
  }
}
