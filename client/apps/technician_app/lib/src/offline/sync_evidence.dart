part of 'sync_service.dart';

// T-05: the evidence upload path moved out of sync_service.dart to keep that
// file under the 400-line hygiene cap (the store/queue logic it drives is
// unchanged). Same library, same private members.

extension _SyncEvidence on SyncService {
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

  /// TCH-03/REC-11: replays a captured-but-unsent vehicle cover.
  ///
  /// Resumes like the item path: a cover already on the server completes the
  /// operation without re-uploading, an interrupted content upload is
  /// re-sent against the same server photo id.
  Future<void> _syncVehicleCover(SyncOperation operation) async {
    final payload = operation.payload;
    final jobId = payload['jobId'] as String;
    final evidenceId = payload['evidenceId'] as String;
    final row = await _findEvidence(
      jobId,
      OfflineStore.vehicleCoverItemId,
      evidenceId,
    );
    if (row == null) {
      await _store.removeOperation(operation.id);
      return;
    }
    final existing = await _api.getVehiclePhoto(jobId);
    if (existing != null && existing.status == 'READY') {
      await _store.markEvidenceReceived(evidenceId);
      return;
    }
    final init = await _api.initVehiclePhoto(
      jobId,
      VehiclePhotoInitRequest(
        mime: row.mimeType,
        bytes: row.bytes.length,
        sha256: row.sha256,
        capturedAt:
            payload['createdAt'] as String? ??
            row.createdAt.toUtc().toIso8601String(),
        captureSource: row.captureSource ?? 'CAMERA',
        deviceId: row.deviceId,
      ),
      idempotencyKey: 'vehicle-cover-$evidenceId',
    );
    if (init.status != 'UPLOADED' && init.status != 'READY') {
      await _api.uploadVehiclePhotoContent(
        jobId,
        init.id,
        row.bytes,
        contentType: row.mimeType,
      );
    }
    if (init.status != 'READY') {
      await _api.completeVehiclePhoto(jobId, init.id);
    }
    await _store.markEvidenceReceived(evidenceId);
  }
}
