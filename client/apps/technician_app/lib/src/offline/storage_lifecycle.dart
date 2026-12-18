import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:technician_app/src/offline/offline_store.dart';

part 'storage_cleanup.dart';

/// T-05: device storage lifecycle for the technician offline layer.
///
/// Everything the offline layer keeps lives inside the Drift/SQLite
/// database (evidence and guide content are BLOBs, not separate files on
/// disk in this build), so the quota is measured over the logical bytes of
/// the offline DB: evidence blobs, guide blobs, cached JSON, queue payloads,
/// local jobs, assessments and conflict payloads.
///
/// Configured with `--dart-define=TECHNICIAN_STORAGE_QUOTA_MB=<mb>`. The
/// technician spec names the knob (G-17) but no number; 512 MB is the
/// default for a phone-sized evidence cache and is documented as an
/// assumption in the T-05 completion report.
const int technicianStorageQuotaMb = int.fromEnvironment(
  'TECHNICIAN_STORAGE_QUOTA_MB',
  defaultValue: 512,
);

/// Logical bytes per configured megabyte.
const int storageBytesPerMb = 1024 * 1024;

/// Usage at/over this fraction of the quota is surfaced as the low-storage
/// state (the shell indicator). Eviction itself only runs once the quota is
/// actually exceeded.
const double storagePressureWatermark = 0.9;

/// Eviction aims below this fraction so one capture does not immediately
/// re-trigger it.
const double storageEvictionTarget = 0.8;

/// How many eviction candidates are read per artifact kind and pass.
const int _candidatePage = 200;

/// A snapshot of local storage usage against the configured quota.
class StorageUsage {
  const StorageUsage({required this.usedBytes, required this.limitBytes});

  final int usedBytes;
  final int limitBytes;

  bool get isOverQuota => usedBytes > limitBytes;

  bool get isLow =>
      limitBytes > 0 && usedBytes >= limitBytes * storagePressureWatermark;
}

/// What one quota pass evicted and how much space it freed.
class StorageEvictionResult {
  const StorageEvictionResult({
    required this.removedArtifacts,
    required this.freedBytes,
    required this.usage,
  });

  final int removedArtifacts;
  final int freedBytes;

  /// Usage after the pass (logical; sizes of deleted rows subtracted).
  final StorageUsage usage;

  bool get evicted => removedArtifacts > 0;
}

/// What post-confirm cleanup removed for one job.
class StorageCleanupResult {
  const StorageCleanupResult({
    required this.jobId,
    this.removedArtifacts = 0,
    this.freedBytes = 0,
    this.keptBecausePending = false,
  });

  final String jobId;
  final int removedArtifacts;
  final int freedBytes;

  /// True when the job still has queued work, an open conflict or an
  /// unsynced local job row, so nothing was touched (never unsynced work).
  final bool keptBecausePending;

  bool get cleaned => removedArtifacts > 0;
}

enum _ArtifactKind { evidence, guide, conflict }

class _Artifact {
  const _Artifact({
    required this.kind,
    required this.size,
    this.evidenceId,
    this.jobId,
    this.itemId,
    this.conflictId,
  });

  final _ArtifactKind kind;
  final int size;
  final String? evidenceId;
  final String? jobId;
  final String? itemId;
  final String? conflictId;
}

/// Quota enforcement, synced-artifact eviction and post-confirm cleanup.
///
/// Policy (T-05):
/// - Never evicted: the sync queue in any state, local job rows, saved
///   assessments, OPEN conflicts, evidence that is not server-confirmed,
///   and evidence of an "active" job (still queued, still an unsynced local
///   create, or carrying an open conflict).
/// - Evictable, oldest first (LRU-by-age): server-confirmed (`RECEIVED`)
///   evidence of settled jobs, then derived guide content of settled jobs,
///   then resolved conflict payloads.
/// - Only the active tenant scope is evicted; usage is measured device-wide.
class StorageLifecycle {
  StorageLifecycle(this.store, {int? quotaBytes, DateTime Function()? now})
    : quotaBytes = quotaBytes ?? technicianStorageQuotaMb * storageBytesPerMb,
      _now = now ?? DateTime.now;

  final OfflineStore store;
  final int quotaBytes;
  final DateTime Function() _now;

  static const String _usageSql =
      'SELECT '
      'COALESCE((SELECT SUM(LENGTH(bytes)) FROM evidence_blobs), 0) + '
      'COALESCE((SELECT SUM(LENGTH(bytes)) FROM guide_blobs), 0) + '
      'COALESCE((SELECT SUM(LENGTH(value)) FROM local_store), 0) + '
      'COALESCE((SELECT SUM(LENGTH(payload)) FROM sync_operations), 0) + '
      'COALESCE((SELECT SUM(LENGTH(payload_json)) FROM offline_jobs), 0) + '
      'COALESCE((SELECT SUM(LENGTH(COALESCE(data_json, \'\')) + '
      'LENGTH(COALESCE(evidence_json, \'\'))) FROM dynamic_assessments), 0) + '
      'COALESCE((SELECT SUM(LENGTH(COALESCE(server_payload_json, \'\')) + '
      'LENGTH(COALESCE(client_payload_json, \'\'))) FROM sync_conflicts), 0) AS used';

  Future<StorageUsage> readUsage() async {
    final row = await store.db.customSelect(_usageSql).getSingle();
    return StorageUsage(
      usedBytes: (row.data['used'] as int?) ?? 0,
      limitBytes: quotaBytes,
    );
  }

  /// Evicts synced artifacts, oldest first, until usage is at or below the
  /// eviction target (or nothing evictable remains). Idempotent: a second
  /// run under quota is a no-op.
  Future<StorageEvictionResult> enforceQuota() async {
    final before = await readUsage();
    if (!before.isOverQuota) {
      return StorageEvictionResult(
        removedArtifacts: 0,
        freedBytes: 0,
        usage: before,
      );
    }
    final target = (quotaBytes * storageEvictionTarget).round();
    final candidates = await _evictableArtifacts();
    var used = before.usedBytes;
    var removed = 0;
    var freed = 0;
    await store.db.transaction(() async {
      for (final artifact in candidates) {
        if (used <= target) break;
        final deleted = await _deleteArtifact(artifact);
        if (deleted == 0) continue;
        used -= artifact.size;
        removed += 1;
        freed += artifact.size;
      }
      if (removed > 0) {
        await _bumpMeta('storage_evicted_artifacts', removed);
        await _bumpMeta('storage_evicted_bytes', freed);
        await _putMeta(
          'storage_last_eviction_at',
          _now().toUtc().toIso8601String(),
        );
      }
    });
    if (removed > 0) {
      debugPrint(
        'T-05 storage: evicted $removed synced artifact(s), freed $freed bytes',
      );
    }
    return StorageEvictionResult(
      removedArtifacts: removed,
      freedBytes: freed,
      usage: StorageUsage(usedBytes: used, limitBytes: quotaBytes),
    );
  }

  // ------------------------------------------------------------ internals

  Future<List<_Artifact>> _evictableArtifacts() async {
    final artifacts = <_Artifact>[];
    final evidence = await store.db
        .customSelect(
          'SELECT evidence_id, job_id, LENGTH(bytes) AS size '
          'FROM evidence_blobs '
          "WHERE state = 'RECEIVED'$_settledGuardForEvidence"
          '$_scopeAnd ORDER BY created_at ASC, evidence_id ASC '
          'LIMIT $_candidatePage',
          variables: _scopeVariables,
        )
        .get();
    for (final row in evidence) {
      artifacts.add(
        _Artifact(
          kind: _ArtifactKind.evidence,
          size: (row.data['size'] as int?) ?? 0,
          evidenceId: row.data['evidence_id'] as String,
          jobId: row.data['job_id'] as String,
        ),
      );
    }
    final guides = await store.db
        .customSelect(
          'SELECT job_id, item_id, LENGTH(bytes) AS size FROM guide_blobs '
          'WHERE 1 = 1$_settledGuardForGuide$_scopeAnd '
          'ORDER BY job_id, item_id LIMIT $_candidatePage',
          variables: _scopeVariables,
        )
        .get();
    for (final row in guides) {
      artifacts.add(
        _Artifact(
          kind: _ArtifactKind.guide,
          size: (row.data['size'] as int?) ?? 0,
          jobId: row.data['job_id'] as String,
          itemId: row.data['item_id'] as String,
        ),
      );
    }
    final conflicts = await store.db
        .customSelect(
          'SELECT id, LENGTH(COALESCE(server_payload_json, \'\')) + '
          "LENGTH(COALESCE(client_payload_json, '')) AS size "
          "FROM sync_conflicts WHERE state != 'OPEN'$_scopeAnd "
          'ORDER BY updated_at ASC LIMIT $_candidatePage',
          variables: _scopeVariables,
        )
        .get();
    for (final row in conflicts) {
      artifacts.add(
        _Artifact(
          kind: _ArtifactKind.conflict,
          size: (row.data['size'] as int?) ?? 0,
          conflictId: row.data['id'] as String,
        ),
      );
    }
    return artifacts;
  }

  /// Never evict artifacts of a job that is still active: queued work, an
  /// unsynced local create, or an open conflict pins all its artifacts.
  static const String _settledJobGuard =
      ' AND NOT EXISTS(SELECT 1 FROM sync_operations o '
      'WHERE o.job_id = {job}) '
      'AND NOT EXISTS(SELECT 1 FROM sync_conflicts c '
      "WHERE c.job_id = {job} AND c.state = 'OPEN') "
      'AND NOT EXISTS(SELECT 1 FROM offline_jobs j '
      'WHERE (j.local_id = {job} OR j.server_job_id = {job}) AND j.state != '
      "'SYNCED')";

  String get _settledGuardForEvidence =>
      _settledJobGuard.replaceAll('{job}', 'evidence_blobs.job_id');

  String get _settledGuardForGuide =>
      _settledJobGuard.replaceAll('{job}', 'guide_blobs.job_id');

  Future<int> _deleteArtifact(_Artifact artifact) {
    return switch (artifact.kind) {
      _ArtifactKind.evidence => _delete(
        'DELETE FROM evidence_blobs WHERE evidence_id = ?$_scopeAnd',
        [artifact.evidenceId, ..._scopeArgs],
      ),
      _ArtifactKind.guide => _delete(
        'DELETE FROM guide_blobs WHERE job_id = ? AND item_id = ?$_scopeAnd',
        [artifact.jobId, artifact.itemId, ..._scopeArgs],
      ),
      _ArtifactKind.conflict => _delete(
        "DELETE FROM sync_conflicts WHERE id = ? AND state != 'OPEN'"
        '$_scopeAnd',
        [artifact.conflictId, ..._scopeArgs],
      ),
    };
  }

  Future<int> _delete(String sql, List<Object?> args) => store.db.customUpdate(
    sql,
    variables: _rawVariables(args),
    updateKind: UpdateKind.delete,
  );

  Future<int> _count(String sql, List<Object?> args) async {
    final row = await store.db
        .customSelect(sql, variables: _rawVariables(args))
        .getSingle();
    return (row.data['c'] as int?) ?? 0;
  }

  Future<int> _sumBytes(String sql, List<Object?> args) async {
    final row = await store.db
        .customSelect(sql, variables: _rawVariables(args))
        .getSingle();
    return (row.data['size'] as int?) ?? 0;
  }

  List<Variable<Object>> _rawVariables(List<Object?> values) => values
      .map<Variable<Object>>((value) => Variable<Object>(value as Object))
      .toList(growable: false);

  String get _scopeAnd {
    final scope = store.scope;
    if (scope == null) return ' AND 0';
    // Appended to an existing WHERE clause, so it cannot start with a verb.
    return ' AND organisation_id = ? AND workshop_id = ? AND user_id = ?'; // gate-allow: literal
  }

  List<Object?> get _scopeArgs {
    final scope = store.scope;
    if (scope == null) return const <Object?>[];
    return <Object?>[scope.organisationId, scope.workshopId, scope.userId];
  }

  List<Variable> get _scopeVariables {
    final scope = store.scope;
    if (scope == null) return const <Variable>[];
    return <Variable>[
      Variable.withString(scope.organisationId),
      Variable.withString(scope.workshopId),
      Variable.withString(scope.userId),
    ];
  }

  Future<String?> _meta(String key) async {
    final rows = await store.db
        .customSelect(
          'SELECT value FROM offline_meta WHERE key = ?',
          variables: [Variable.withString(key)],
        )
        .get();
    return rows.isEmpty ? null : rows.first.data['value'] as String;
  }

  Future<void> _putMeta(String key, String value) async {
    await store.db.customStatement(
      'INSERT OR REPLACE INTO offline_meta (key, value) VALUES (?, ?)',
      [key, value],
    );
  }

  Future<void> _bumpMeta(String key, int delta) async {
    final current = int.tryParse(await _meta(key) ?? '') ?? 0;
    await _putMeta(key, '${current + delta}');
  }
}
