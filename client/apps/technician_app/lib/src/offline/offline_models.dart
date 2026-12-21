import 'dart:typed_data';

class SyncOperation {
  const SyncOperation({
    required this.id,
    required this.jobId,
    required this.type,
    required this.payload,
    required this.state,
    required this.attempts,
    required this.lastError,
    required this.createdAt,
    this.nextAttemptAt,
  });

  final String id;
  final String jobId;
  final String type;
  final Map<String, dynamic> payload;
  final String state;
  final int attempts;
  final String? lastError;
  final DateTime createdAt;

  /// Persisted backoff deadline (T-04): the earliest next automatic retry.
  /// Null means "retry now" (never failed, or manually re-queued).
  final DateTime? nextAttemptAt;

  bool get isPending =>
      state == 'PENDING' || state == 'FAILED' || state == 'SYNCING';
  bool get isConflict => state == 'CONFLICT';

  /// Whether an automatic drain must skip this operation for now.
  bool isDeferredAt(DateTime now) {
    final due = nextAttemptAt;
    return due != null && due.isAfter(now);
  }

  SyncOperation copyWith({
    String? state,
    int? attempts,
    String? lastError,
    DateTime? nextAttemptAt,
  }) => SyncOperation(
    id: id,
    jobId: jobId,
    type: type,
    payload: payload,
    state: state ?? this.state,
    attempts: attempts ?? this.attempts,
    lastError: lastError ?? this.lastError,
    createdAt: createdAt,
    nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
  );
}

/// `offline_jobs.state` values (JC-05).
abstract final class LocalJobState {
  /// Created on this device, not yet on the server.
  static const String local = 'LOCAL';

  /// A replay attempt is in flight (idempotent: safe to retry after a crash).
  static const String syncing = 'SYNCING';

  /// The server created (or replayed) the job; [LocalJob.serverJobId] is set.
  static const String synced = 'SYNCED';

  /// The server permanently rejected the create. The local job and its
  /// evidence are RETAINED (never silently deleted) and can be retried.
  static const String rejected = 'REJECTED';
}

/// A job created on this device and its server id mapping (JC-05).
///
/// [payload] is the `POST /technician/jobs` body exactly as the New Job form
/// built it; it is kept for every state so a rejected create stays editable
/// and retryable. Dependent operations (assessments/evidence) reference
/// [localId] until the create succeeds, then they are remapped to
/// [serverJobId].
class LocalJob {
  const LocalJob({
    required this.localId,
    required this.payload,
    required this.state,
    required this.createdAt,
    this.serverJobId,
    this.serverReference,
    this.rejectReason,
  });

  final String localId;
  final Map<String, dynamic> payload;
  final String state;
  final DateTime createdAt;
  final String? serverJobId;
  final String? serverReference;
  final String? rejectReason;

  bool get isSynced => state == LocalJobState.synced;
  bool get isRejected => state == LocalJobState.rejected;

  /// What the UI shows until the server mints `JOB-…`.
  String get reference => serverReference ?? localId;
}

class LocalEvidence {
  const LocalEvidence({
    required this.id,
    required this.jobId,
    required this.itemId,
    required this.mimeType,
    required this.sha256,
    required this.bytes,
    required this.state,
    required this.createdAt,
    this.type = 'PHOTO',
    this.captionEn,
    this.captionAr,
    this.posterBase64,
    this.durationMs,
    this.captureSource,
    this.deviceId,
    this.width,
    this.height,
    this.rejectReason,
  });

  final String id;
  final String jobId;
  final String itemId;
  final String mimeType;
  final String sha256;
  final Uint8List bytes;
  final String state;
  final DateTime createdAt;
  final String type;
  final String? captionEn;
  final String? captionAr;
  final String? posterBase64;
  final int? durationMs;
  final String? captureSource;
  final String? deviceId;
  final int? width;
  final int? height;

  /// TCH-03/REC-11: the encoded permanent refusal (`EvidenceRejection` JSON)
  /// when the server rejected this upload for good; null otherwise.
  final String? rejectReason;

  /// A permanently refused upload is retained (never retried automatically).
  bool get isRejected => state == 'REJECTED';
}

class SyncQueueStatus {
  const SyncQueueStatus({
    required this.pending,
    required this.failed,
    required this.conflicts,
    this.rejected = 0,
  });

  final int pending;
  final int failed;
  final int conflicts;

  /// JC-05: retained operations the server permanently rejected; they wait
  /// for an explicit retry (never drained automatically).
  final int rejected;

  int get total => pending + failed + conflicts + rejected;

  bool get isEmpty => total == 0;

  bool get hasConflicts => conflicts > 0;
}

class SyncConflictRecord {
  const SyncConflictRecord({
    required this.id,
    required this.jobId,
    required this.itemCode,
    required this.clientRevision,
    required this.serverRevision,
    required this.serverPayloadJson,
    required this.clientPayloadJson,
    required this.state,
    required this.createdAt,
  });

  final String id;
  final String jobId;
  final String itemCode;
  final int clientRevision;
  final int serverRevision;
  final String? serverPayloadJson;
  final String? clientPayloadJson;
  final String state;
  final DateTime createdAt;

  bool get isOpen => state == 'OPEN';
}
