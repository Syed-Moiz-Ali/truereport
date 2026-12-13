import 'dart:convert';

import 'package:core/core.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_api.dart';

class SyncReport {
  const SyncReport({
    required this.synced,
    required this.failed,
    required this.conflicts,
  });

  final int synced;
  final int failed;
  final int conflicts;
}

class SyncService {
  SyncService(this._api, this._store);

  final TechnicianApi _api;
  final OfflineStore _store;

  Future<SyncReport> syncAll() async {
    final operations = await _store.pendingOperations();
    // FIX.3/D-C2 drain order: assessments always drain before evidence for
    // the same item, so evidence attaches to an already-saved assessment.
    // If an assessment fails or conflicts in this run, its evidence stays
    // queued untouched (never uploaded against a missing assessment, so no
    // orphan server rows); it drains on a later run once resolved.
    final ordered = List<SyncOperation>.of(operations)
      ..sort((a, b) {
        final byRank = _drainRank(a.type).compareTo(_drainRank(b.type));
        if (byRank != 0) return byRank;
        return a.createdAt.compareTo(b.createdAt);
      });
    final blockedItems = <String>{};
    var synced = 0;
    var failed = 0;
    var conflicts = 0;
    for (final operation in ordered) {
      if (operation.state == 'CONFLICT') {
        conflicts += 1;
        continue;
      }
      if (operation.type == 'evidence_clean' &&
          blockedItems.contains(_itemKey(operation))) {
        failed += 1;
        continue;
      }
      await _store.setOperationState(operation.id, 'SYNCING');
      try {
        await _process(operation);
        synced += 1;
      } on AppFailure catch (error) {
        final isConflict =
            error.statusCode == 409 ||
            error.code.contains('CONFLICT') ||
            error.code.contains('VERSION');
        if (operation.type == 'assessment_clean') {
          blockedItems.add(_itemKey(operation));
        }
        if (isConflict) {
          conflicts += 1;
          await _store.setOperationState(
            operation.id,
            'CONFLICT',
            error: error.code,
            attempts: operation.attempts + 1,
          );
        } else {
          failed += 1;
          await _store.setOperationState(
            operation.id,
            'FAILED',
            error: error.code,
            attempts: operation.attempts + 1,
          );
        }
      } on Object {
        failed += 1;
        if (operation.type == 'assessment_clean') {
          blockedItems.add(_itemKey(operation));
        }
        await _store.setOperationState(
          operation.id,
          'FAILED',
          error: 'NETWORK',
          attempts: operation.attempts + 1,
        );
      }
    }
    return SyncReport(synced: synced, failed: failed, conflicts: conflicts);
  }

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
      case 'assessment_clean':
        await _syncCleanAssessment(operation);
      case 'evidence_clean':
        await _syncCleanEvidence(operation);
      default:
        // A queued operation from a removed route can never be replayed.
        await _store.removeOperation(operation.id);
    }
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
