import 'dart:convert';

import 'package:core/core.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_backoff.dart';
import 'package:technician_app/src/offline/sync_report.dart';
import 'package:technician_app/src/technician_api.dart';

export 'package:technician_app/src/offline/sync_report.dart' show SyncReport;

class SyncService {
  SyncService(
    this._api,
    this._store, {
    this.backoff = const SyncBackoffPolicy(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final TechnicianApi _api;
  final OfflineStore _store;
  final SyncBackoffPolicy backoff;
  final DateTime Function() _now;

  /// Automatic drains (connectivity regained, background flush) pass
  /// [respectBackoff] so operations still inside their persisted retry
  /// window are deferred; manual drains retry immediately.
  Future<SyncReport> syncAll({bool respectBackoff = false}) async {
    var synced = 0;
    var failed = 0;
    var conflicts = 0;
    var rejected = 0;
    var held = 0;
    final now = _now();

    // Phase 1 (JC-05): local job creates first. A successful create remaps
    // its dependents from the local id to the server id, so phase 2 reads
    // the queue again below.
    for (final operation in await _store.pendingOperations()) {
      if (operation.type != 'job_create') continue;
      if (respectBackoff && operation.isDeferredAt(now)) continue;
      final outcome = await _drain(operation, <String>{});
      synced += outcome.synced;
      failed += outcome.failed;
      conflicts += outcome.conflicts;
      rejected += outcome.rejected;
    }

    // Phase 2: everything else. Assessments drain before evidence for the
    // same item (evidence attaches to an already-saved assessment; if the
    // assessment fails or conflicts its evidence stays queued untouched).
    // JC-05: ops of a job whose create has not succeeded are held - never
    // sent, state untouched, creation order preserved.
    final unsyncedJobs = await _store.unsyncedLocalJobIds();
    final blockedItems = <String>{};
    final operations = List<SyncOperation>.of(await _store.pendingOperations())
      ..sort((a, b) {
        final byRank = _drainRank(a.type).compareTo(_drainRank(b.type));
        if (byRank != 0) return byRank;
        return a.createdAt.compareTo(b.createdAt);
      });
    for (final operation in operations) {
      if (operation.type == 'job_create') continue;
      if (unsyncedJobs.contains(operation.jobId)) {
        held += 1;
        continue;
      }
      if (respectBackoff && operation.isDeferredAt(now)) {
        // Evidence waits too: never upload against an unsent assessment.
        if (operation.type == 'assessment_clean') {
          blockedItems.add(_itemKey(operation));
        }
        continue;
      }
      final outcome = await _drain(operation, blockedItems);
      synced += outcome.synced;
      failed += outcome.failed;
      conflicts += outcome.conflicts;
      rejected += outcome.rejected;
    }
    return SyncReport(
      synced: synced,
      failed: failed,
      conflicts: conflicts,
      rejected: rejected,
      held: held,
    );
  }

  /// Persisted backoff deadline for the next attempt after a failure.
  DateTime _nextAttempt(int attempts, {Duration? retryAfter}) =>
      _now().add(backoff.delayFor(attempts: attempts, retryAfter: retryAfter));

  /// Re-queues rejected job creates in the active scope (suspended
  /// organisation reactivated, branch toggle re-enabled, template fixed) and
  /// returns how many. The technician retry UI is JC-06; call [syncAll]
  /// afterwards to replay them.
  Future<int> retryRejected() => _store.retryRejectedJobCreates();

  Future<({int synced, int failed, int conflicts, int rejected})> _drain(
    SyncOperation operation,
    Set<String> blockedItems,
  ) async {
    if (operation.state == 'CONFLICT') {
      return (synced: 0, failed: 0, conflicts: 1, rejected: 0);
    }
    if (operation.state == 'REJECTED') {
      return (synced: 0, failed: 0, conflicts: 0, rejected: 1);
    }
    if (operation.type == 'evidence_clean' &&
        blockedItems.contains(_itemKey(operation))) {
      return (synced: 0, failed: 1, conflicts: 0, rejected: 0);
    }
    await _store.setOperationState(operation.id, 'SYNCING');
    try {
      await _process(operation);
      return (synced: 1, failed: 0, conflicts: 0, rejected: 0);
    } on AppFailure catch (error) {
      if (operation.type == 'job_create') {
        // Permanent rejection (validation, disabled toggle, suspended org,
        // ...): rejected-but-retained, never deleted, retried only through
        // [retryRejected]. Anything else goes back to LOCAL for the next run.
        if (_isCreateRejection(error)) {
          await _store.markLocalJobRejected(
            localId: _localIdOf(operation),
            reason: error.code,
          );
          return (synced: 0, failed: 0, conflicts: 0, rejected: 1);
        }
        await _store.markLocalJobPending(_localIdOf(operation));
      }
      final isConflict =
          error.statusCode == 409 ||
          error.code.contains('CONFLICT') ||
          error.code.contains('VERSION');
      if (operation.type == 'assessment_clean') {
        blockedItems.add(_itemKey(operation));
      }
      final attempts = operation.attempts + 1;
      if (isConflict) {
        // Conflicts are resolved by the technician, never retried on a
        // deadline: no backoff is scheduled for them.
        await _store.setOperationState(
          operation.id,
          'CONFLICT',
          error: error.code,
          attempts: attempts,
        );
        return (synced: 0, failed: 0, conflicts: 1, rejected: 0);
      }
      await _store.setOperationState(
        operation.id,
        'FAILED',
        error: error.code,
        attempts: attempts,
        nextAttemptAt: _nextAttempt(attempts, retryAfter: error.retryAfter),
      );
      return (synced: 0, failed: 1, conflicts: 0, rejected: 0);
    } on Object {
      if (operation.type == 'assessment_clean') {
        blockedItems.add(_itemKey(operation));
      }
      if (operation.type == 'job_create') {
        await _store.markLocalJobPending(_localIdOf(operation));
      }
      final attempts = operation.attempts + 1;
      await _store.setOperationState(
        operation.id,
        'FAILED',
        error: 'NETWORK',
        attempts: attempts,
        nextAttemptAt: _nextAttempt(attempts),
      );
      return (synced: 0, failed: 1, conflicts: 0, rejected: 0);
    }
  }

  /// A 4xx the user must fix before retrying: validation, disabled toggle,
  /// suspended organisation, cross-branch template... Auth (401) and
  /// throttling (429) stay retryable.
  static bool _isCreateRejection(AppFailure error) {
    final status = error.statusCode;
    return status != null &&
        status >= 400 &&
        status < 500 &&
        status != 401 &&
        status != 429;
  }

  static String _localIdOf(SyncOperation operation) =>
      operation.payload['localId'] as String? ?? operation.jobId;

  static int _drainRank(String type) => switch (type) {
    'assessment_clean' => 0,
    'evidence_clean' => 1,
    _ => 2,
  };

  static String _itemKey(SyncOperation operation) {
    final payload = operation.payload;
    final itemCode = (payload['itemCode'] ?? payload['itemId'] ?? '') as String;
    return '${operation.jobId}|$itemCode';
  }

  Future<void> _process(SyncOperation operation) async {
    switch (operation.type) {
      case 'job_create':
        await _syncJobCreate(operation);
      case 'assessment_clean':
        await _syncCleanAssessment(operation);
      case 'evidence_clean':
        await _syncCleanEvidence(operation);
      default:
        // A queued operation from a removed route can never be replayed.
        await _store.removeOperation(operation.id);
    }
  }

  /// Replays one locally created job. The idempotency key is the op id, so a
  /// retry after a lost response returns the already-created job and its id
  /// is adopted instead of creating a duplicate.
  Future<void> _syncJobCreate(SyncOperation operation) async {
    final localId = _localIdOf(operation);
    final job = operation.payload['job'] as Map<String, dynamic>;
    await _store.markLocalJobSyncing(localId);
    // M3-02/JC-08: mark the request as an offline replay so the server accepts
    // and flags hard-meter overage (D-J4) instead of blocking the sync. It
    // never bypasses suspension - a suspended org still rejects (retained).
    final created = await _api.createJob(<String, dynamic>{
      ...job,
      'offlineReplay': true,
    }, idempotencyKey: operation.id);
    await _store.markLocalJobSynced(
      localId: localId,
      serverJobId: created.id,
      serverReference: created.reference,
    );
  }

  Future<void> _syncCleanAssessment(SyncOperation operation) async {
    final payload = operation.payload;
    final jobId = payload['jobId'] as String;
    final itemCode = payload['itemCode'] as String;
    final clientRevision = payload['clientRevision'] as int? ?? 1;
    final mutation = SyncMutation.fromJson(
      payload['mutation'] as Map<String, dynamic>,
    );
    final SyncResult result;
    try {
      result = await _api.sync(
        jobId,
        SyncRequest(clientRevision: clientRevision, mutations: [mutation]),
      );
    } on AppFailure catch (error) {
      // A thrown 409 carries no server payload; still record the conflict
      // (with the client payload) so the operation stays resolvable
      // instead of failing silently. The in-band conflicts path below is
      // the normal server shape and records both payloads.
      if (error.statusCode == 409) {
        final baseVersion = payload['baseVersion'] as int? ?? 0;
        await _store.recordSyncConflict(
          jobId: jobId,
          conflict: Conflict(
            itemCode: itemCode,
            clientRevision: clientRevision,
            serverRevision: baseVersion + 1,
            serverPayloadJson: null,
            clientPayloadJson: jsonEncode(mutation.toJson()),
          ),
        );
        await _store.markCleanAssessmentConflict(
          jobId: jobId,
          itemCode: itemCode,
        );
      }
      rethrow;
    }
    if (result.hasConflicts) {
      var matched = false;
      for (final conflict in result.conflicts) {
        await _store.recordSyncConflict(jobId: jobId, conflict: conflict);
        if (conflict.itemCode == itemCode) {
          matched = true;
        }
      }
      if (matched) {
        await _store.markCleanAssessmentConflict(
          jobId: jobId,
          itemCode: itemCode,
        );
      }
      throw const AppFailure(
        code: 'SYNC_CONFLICT',
        messageKey: 'error.sync.conflict',
      );
    }
    await _store.markCleanAssessmentReceived(jobId: jobId, itemCode: itemCode);
  }

  Future<void> _syncCleanEvidence(SyncOperation operation) async {
    final payload = operation.payload;
    final jobId = payload['jobId'] as String;
    final itemCode = (payload['itemCode'] ?? payload['itemId']) as String;
    final evidenceId = payload['evidenceId'] as String;
    final evidence = await _findEvidence(jobId, itemCode, evidenceId);
    if (evidence == null) {
      await _store.removeOperation(operation.id);
      return;
    }
    // Idempotent resume (FIX.3/D-C2): a previous attempt may have left a
    // server row for this sha. Only a VERIFIED row means "done" — a
    // PENDING row (content never landed) or UPLOADED row (interrupted
    // before complete) is resumed against the *same* server evidence id,
    // so a retry never duplicates evidence and never loses the upload.
    Evidence? existingRow;
    for (final item in await _api.evidenceList(jobId, itemCode)) {
      if (item.sha256 == evidence.sha256) {
        existingRow = item;
        break;
      }
    }
    if (existingRow != null && existingRow.status == 'VERIFIED') {
      await _store.markEvidenceReceived(evidenceId);
      return;
    }
    final String serverEvidenceId;
    final String serverStatus;
    if (existingRow != null) {
      serverEvidenceId = existingRow.id;
      serverStatus = existingRow.status;
    } else {
      final init = await _api.cleanInitEvidence(
        jobId,
        itemCode,
        EvidenceInitRequest(
          type: evidence.type,
          mime: evidence.mimeType,
          bytes: evidence.bytes.length,
          sha256: evidence.sha256,
          capturedAt: payload['createdAt'] as String?,
          captureSource: evidence.captureSource,
          deviceId: evidence.deviceId,
          width: evidence.width,
          height: evidence.height,
          durationMs: evidence.durationMs,
          captionEn: evidence.captionEn,
          captionAr: evidence.captionAr,
          posterBase64: evidence.posterBase64,
        ),
        idempotencyKey: 'evidence-$evidenceId',
      );
      serverEvidenceId = init.id;
      serverStatus = init.status;
      if (serverStatus == 'VERIFIED') {
        await _store.markEvidenceReceived(evidenceId);
        return;
      }
    }
    if (serverStatus != 'UPLOADED') {
      await _api.uploadEvidenceContent(
        jobId,
        itemCode,
        serverEvidenceId,
        evidence.bytes,
        // The content endpoint consumes application/octet-stream only
        // (the real mime is declared at init); sending the evidence mime
        // here is what produced the offline-drain 415s.
        contentType: 'application/octet-stream',
      );
    }
    await _api.cleanCompleteEvidence(
      jobId,
      itemCode,
      serverEvidenceId,
      EvidenceCompleteRequest(
        captionEn: evidence.captionEn,
        captionAr: evidence.captionAr,
        posterBase64: evidence.posterBase64,
      ),
    );
    await _store.markEvidenceReceived(evidenceId);
  }

  Future<LocalEvidence?> _findEvidence(
    String jobId,
    String itemId,
    String evidenceId,
  ) async {
    final items = await _store.evidenceForItem(jobId, itemId);
    for (final item in items) {
      if (item.id == evidenceId) {
        return item;
      }
    }
    return null;
  }
}
