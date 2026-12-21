import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_scope.dart';
import 'package:uuid/uuid.dart';

class OfflineStore {
  OfflineStore(this.db, {this.strictScope = true});

  final OfflineDatabase db;

  /// When true (production), an unbound scope fails closed: tenant reads
  /// match no row and writes throw instead of touching unscoped rows.
  /// Tests that drive the store directly may opt out to exercise the
  /// pre-v2 unscoped behaviour.
  final bool strictScope;

  OfflineScope? _scope;
  Future<void>? _opening;
  Future<void> _bindingChain = Future<void>.value();

  /// The active tenant scope (M1-11), bound from the signed-in session in
  /// production (`offlineStoreProvider`); null when signed out.
  OfflineScope? get scope => _scope;

  /// Rebinds the active scope synchronously (no I/O), so the very next
  /// query already filters by the new branch/user.
  void setScope(OfflineScope? scope) => _scope = scope;

  bool get _unbound => _scope == null;

  Future<void> _ensure() => _opening ??= _createSchema();

  Future<void> _createSchema() async {
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS local_store ('
      'key TEXT PRIMARY KEY NOT NULL, '
      'value TEXT NOT NULL, '
      'updated_at INTEGER NOT NULL)',
    );
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS sync_operations ('
      'id TEXT PRIMARY KEY NOT NULL, '
      'job_id TEXT NOT NULL, '
      'operation_type TEXT NOT NULL, '
      'payload TEXT NOT NULL, '
      'state TEXT NOT NULL, '
      'attempts INTEGER NOT NULL DEFAULT 0, '
      'last_error TEXT, '
      'created_at INTEGER NOT NULL, '
      'updated_at INTEGER NOT NULL)',
    );
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS evidence_blobs ('
      'evidence_id TEXT PRIMARY KEY NOT NULL, '
      'job_id TEXT NOT NULL, '
      'item_id TEXT NOT NULL, '
      'mime_type TEXT NOT NULL, '
      'sha256 TEXT NOT NULL, '
      'bytes BLOB NOT NULL, '
      'state TEXT NOT NULL, '
      'created_at INTEGER NOT NULL)',
    );
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS guide_blobs ('
      'job_id TEXT NOT NULL, '
      'item_id TEXT NOT NULL, '
      'content_type TEXT NOT NULL, '
      'bytes BLOB NOT NULL, '
      'PRIMARY KEY (job_id, item_id))',
    );
    await _ensureColumns('evidence_blobs', {
      'type': "TEXT NOT NULL DEFAULT 'PHOTO'",
      'caption_en': 'TEXT',
      'caption_ar': 'TEXT',
      'poster_base64': 'TEXT',
      'duration_ms': 'INTEGER',
      'capture_source': 'TEXT',
      'device_id': 'TEXT',
      'width': 'INTEGER',
      'height': 'INTEGER',
      // TCH-03/REC-11: the persisted permanent refusal (encoded
      // `EvidenceRejection`), so REJECTED + reason survive a restart.
      'reject_reason': 'TEXT',
    });
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS dynamic_assessments ('
      'job_id TEXT NOT NULL, '
      'item_code TEXT NOT NULL, '
      'result_code TEXT, '
      'score INTEGER, '
      'issue_values_json TEXT, '
      'measurements_json TEXT, '
      'notes_en TEXT, '
      'notes_ar TEXT, '
      'client_revision INTEGER NOT NULL, '
      'base_version INTEGER NOT NULL, '
      'state TEXT NOT NULL, '
      'data_json TEXT, '
      'evidence_json TEXT, '
      'updated_at INTEGER NOT NULL, '
      'PRIMARY KEY (job_id, item_code))',
    );
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS sync_conflicts ('
      'id TEXT PRIMARY KEY NOT NULL, '
      'job_id TEXT NOT NULL, '
      'item_code TEXT NOT NULL, '
      'client_revision INTEGER NOT NULL, '
      'server_revision INTEGER NOT NULL, '
      'server_payload_json TEXT, '
      'client_payload_json TEXT, '
      'state TEXT NOT NULL, '
      'created_at INTEGER NOT NULL, '
      'updated_at INTEGER NOT NULL)',
    );
    // M1-11 schema v2 objects (also created by the drift migration).
    await db.customStatement(offlineJobsTableDdl);
    await db.customStatement(offlineMetaTableDdl);
    for (final table in offlineScopedTables) {
      await _ensureColumns(table, {
        for (final column in offlineScopeColumns) column: 'TEXT',
      });
    }
    // T-04: additive columns, ensured at open exactly like the evidence
    // extras above, so an existing v2 database upgrades without a schema
    // version bump (Q134 keeps the hand-written schema).
    await _ensureColumns('sync_operations', {'next_attempt_at': 'INTEGER'});
    await _ensureColumns('sync_conflicts', {
      'resolution': 'TEXT',
      'resolved_at': 'INTEGER',
    });
    for (final ddl in offlineScopeIndexes.values) {
      await db.customStatement(ddl);
    }
    // Phase 6: the legacy routes are gone, so their queued work can never be
    // replayed. Drop those entries and any orphaned legacy capture.
    await db.customStatement(
      "DELETE FROM sync_operations WHERE operation_type IN "
      "('assessment','evidence','customer','vehicle','consent')",
    );
    // REJECTED rows are retained work (TCH-03/REC-11): their reason is what
    // the technician acts on, so they are never dropped as orphans.
    await db.customStatement(
      "DELETE FROM evidence_blobs WHERE state NOT IN ('RECEIVED', 'REJECTED') "
      "AND NOT EXISTS("
      "SELECT 1 FROM sync_operations WHERE sync_operations.id = "
      "'evidence-' || evidence_blobs.evidence_id)",
    );
  }

  Future<void> _ensureColumns(String table, Map<String, String> columns) async {
    final rows = await db.customSelect('PRAGMA table_info($table)').get();
    final existing = rows
        .map((row) => row.data['name']?.toString())
        .whereType<String>()
        .toSet();
    for (final entry in columns.entries) {
      if (!existing.contains(entry.key)) {
        await db.customStatement(
          'ALTER TABLE $table ADD COLUMN ${entry.key} ${entry.value}',
        );
      }
    }
  }

  Future<void> close() => db.close();

  // ------------------------------------------------------------- scoping
  //
  // M1-11: every offline row carries the (organisationId, workshopId,
  // userId) it was written under and every read/write filters by the active
  // scope. The unsynced queue of a previous assignment is therefore
  // retained but invisible: never deleted, never replayed under the new
  // branch (founder decision 2026-12-16).

  static const String _scopeColumns = ', organisation_id, workshop_id, user_id';
  static const String _scopePlaceholders = ', ?, ?, ?';

  List<Object?> _scopeValues() {
    final scope = _scope;
    return scope == null
        ? const <Object?>[null, null, null]
        : <Object?>[scope.organisationId, scope.workshopId, scope.userId];
  }

  List<Variable> _scopeVariables() {
    final scope = _scope;
    return scope == null
        ? const <Variable>[]
        : <Variable>[
            Variable.withString(scope.organisationId),
            Variable.withString(scope.workshopId),
            Variable.withString(scope.userId),
          ];
  }

  /// Plain argument values matching [_scopeAnd] for `customStatement`
  /// (which takes raw values, not [Variable]s).
  List<Object?> _scopeArgs() {
    final scope = _scope;
    return scope == null
        ? const <Object?>[]
        : <Object?>[scope.organisationId, scope.workshopId, scope.userId];
  }

  /// ` AND <scope predicate>` for statements that already have a WHERE.
  String get _scopeAnd {
    if (_scope != null) {
      return ' AND organisation_id = ? AND workshop_id = ? AND user_id = ?';
    }
    // Strict mode with no scope fails closed: matches no row.
    return strictScope ? ' AND 0' : '';
  }

  /// `WHERE <conditions AND scope>`; a strict unbound store matches nothing.
  String _where(List<String> conditions) {
    final scope = _scope;
    final all = <String>[
      ...conditions,
      if (scope != null) ...[
        'organisation_id = ?',
        'workshop_id = ?',
        'user_id = ?',
      ],
      if (_unbound && strictScope) '0',
    ];
    return all.isEmpty ? '' : 'WHERE ${all.join(' AND ')} ';
  }

  List<Variable> _whereVariables(List<Variable> variables) => <Variable>[
    ...variables,
    ..._scopeVariables(),
  ];

  void _requireScopeForWrite() {
    if (_unbound && strictScope) {
      throw StateError('Offline store scope is not bound');
    }
  }

  /// Binds the store to [next] and keeps account data consistent with it.
  ///
  /// The first sign-in after the v1→v2 upgrade adopts the unattributed
  /// legacy rows (single-user device assumption, M1 spec §I; multi-user
  /// devices documented in Q70). An account change
  /// ([OfflineScope.accountKey]) wipes account data while the unsynced queue
  /// is kept; a mere branch switch only rebinds the scope and never wipes
  /// (founder decision 2026-12-16). Calls are serialised so a sign-out
  /// wipe can never interleave with a sign-in adoption.
  Future<void> bindScope(OfflineScope? next) {
    setScope(next);
    return _enqueueBinding(() => _bindScope(next));
  }

  Future<void> _bindScope(OfflineScope? next) async {
    await _ensure();
    if (next == null) {
      return;
    }
    final bound = await _meta('bound_account');
    if (bound != null && bound != next.accountKey) {
      await _clearAccountData();
    }
    await _putMeta('bound_account', next.accountKey);
    for (final table in offlineScopedTables) {
      await db.customStatement(
        'UPDATE $table SET organisation_id = ?, workshop_id = ?, user_id = ? '
        'WHERE organisation_id IS NULL',
        [next.organisationId, next.workshopId, next.userId],
      );
    }
  }

  /// Sign-out wipe (M1-11): clears account-scoped local data but KEEPS the
  /// unsynced queue and the rows it needs for replay or management recovery.
  ///
  /// Cleared: cached jobs/checklists/evidence/templates (`local_store`),
  /// cached guide content, evidence already on the server, assessments the
  /// server already has, resolved conflicts.
  /// Kept (never silently deleted, 2026-12-16 decision): `sync_operations`
  /// in every state (the queue), evidence blobs a queued operation still
  /// needs, unresolved assessments (LOCAL_ONLY/CONFLICT), OPEN conflicts,
  /// and the device-level `offline_meta` marker. Retained rows stay bound to
  /// their original scope and are recovered by management or by the same
  /// technician signing back in.
  Future<void> clearAccountData() => _enqueueBinding(_clearAccountData);

  Future<void> _clearAccountData() async {
    await _ensure();
    await db.customStatement('DELETE FROM local_store');
    await db.customStatement('DELETE FROM guide_blobs');
    // A rejected capture is retained like unsynced work: it waits for the
    // technician to replace or delete it, never disappears silently.
    await db.customStatement(
      "DELETE FROM evidence_blobs WHERE state != 'REJECTED' AND NOT EXISTS ("
      'SELECT 1 FROM sync_operations WHERE sync_operations.id = '
      "'evidence-' || evidence_blobs.evidence_id)",
    );
    await db.customStatement(
      "DELETE FROM dynamic_assessments WHERE state = 'RECEIVED'",
    );
    await db.customStatement(
      "DELETE FROM sync_conflicts WHERE state != 'OPEN'",
    );
  }

  Future<void> _enqueueBinding(Future<void> Function() action) {
    final run = _bindingChain.then((_) => action());
    _bindingChain = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<String?> _meta(String key) async {
    await _ensure();
    final rows = await db
        .customSelect(
          'SELECT value FROM offline_meta WHERE key = ?',
          variables: [Variable.withString(key)],
        )
        .get();
    return rows.isEmpty ? null : rows.first.data['value'] as String;
  }

  Future<void> _putMeta(String key, String value) async {
    await _ensure();
    await db.customStatement(
      'INSERT OR REPLACE INTO offline_meta (key, value) VALUES (?, ?)',
      [key, value],
    );
  }

  // ------------------------------------------------------- clean API cache
  //
  // Caching the clean payload JSON is what lets a technician open a job and
  // keep capturing with no connectivity.

  Future<void> saveCleanChecklist(Checklist checklist) async {
    await _put('clean_checklist:${checklist.job.id}', jsonEncode(checklist));
  }

  Future<Checklist?> loadCleanChecklist(String jobId) async {
    final raw = await _get('clean_checklist:$jobId');
    return raw == null
        ? null
        : Checklist.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveCleanJobsPage(String key, JobSummaryPage page) async {
    await _put('clean_jobs:$key', jsonEncode(page));
  }

  Future<JobSummaryPage?> loadCleanJobsPage(String key) async {
    final raw = await _get('clean_jobs:$key');
    return raw == null
        ? null
        : JobSummaryPage.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  // -------------------------------------------------- self-service templates
  //
  // JC-06 prefetch (founder decision 2026-12-10): every self-service template
  // detail the picker sees is cached here, so an offline checklist can be
  // built from it. Sign-out clears `local_store` (clearAccountData), which is
  // the documented template-cache lifecycle.

  static String selfServiceTemplateKey(String versionId) =>
      'self_service_template:$versionId';

  Future<void> saveSelfServiceTemplate(
    String versionId,
    Map<String, dynamic> json,
  ) => _put(selfServiceTemplateKey(versionId), jsonEncode(json));

  /// Every prefetched template detail in the active scope, oldest key first.
  Future<List<Map<String, dynamic>>> loadSelfServiceTemplates() async {
    await _ensure();
    final rows = await db
        .customSelect(
          "SELECT value FROM local_store "
          "WHERE key LIKE 'self_service_template:%'$_scopeAnd ORDER BY key",
          variables: _scopeVariables(),
        )
        .get();
    return rows
        .map((row) => jsonDecode(row.data['value'] as String))
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<void> saveCleanEvidence(
    String jobId,
    String itemCode,
    List<Evidence> evidence,
  ) async {
    await _put(
      'clean_evidence:$jobId:$itemCode',
      jsonEncode(evidence.map((value) => value.toJson()).toList()),
    );
  }

  Future<List<Evidence>?> loadCleanEvidence(
    String jobId,
    String itemCode,
  ) async {
    final raw = await _get('clean_evidence:$jobId:$itemCode');
    if (raw == null) {
      return null;
    }
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((value) => Evidence.fromJson(value as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// Removes evidence that never reached the server.
  Future<void> deleteLocalEvidence(String evidenceId) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'DELETE FROM evidence_blobs WHERE evidence_id = ?$_scopeAnd',
      [evidenceId, ..._scopeArgs()],
    );
    await removeOperation('evidence-$evidenceId');
  }

  Future<LocalEvidence> queueEvidence({
    required String jobId,
    required String itemId,
    required Uint8List bytes,
    required String mimeType,
    required String sha256,
    String type = 'PHOTO',
    String? captionEn,
    String? captionAr,
    String? posterBase64,
    int? durationMs,
    String? captureSource,
    String? deviceId,
    int? width,
    int? height,
    String? capturedAt,
    bool clean = false,
  }) async {
    final row = await _insertEvidence(
      jobId: jobId,
      itemId: itemId,
      bytes: bytes,
      mimeType: mimeType,
      sha256: sha256,
      state: 'PENDING',
      type: type,
      captionEn: captionEn,
      captionAr: captionAr,
      posterBase64: posterBase64,
      durationMs: durationMs,
      captureSource: captureSource,
      deviceId: deviceId,
      width: width,
      height: height,
    );
    await _queue(
      id: 'evidence-${row.id}',
      jobId: jobId,
      type: clean ? 'evidence_clean' : 'evidence',
      payload: {
        'evidenceId': row.id,
        'jobId': jobId,
        'itemId': itemId,
        'itemCode': itemId,
        'mime': mimeType,
        'sha256': sha256,
        'type': type,
        'captionEn': captionEn,
        'captionAr': captionAr,
        'posterBase64': posterBase64,
        'durationMs': durationMs,
        'captureSource': captureSource,
        'deviceId': deviceId,
        'width': width,
        'height': height,
        'createdAt': capturedAt ?? row.createdAt.toUtc().toIso8601String(),
      },
    );
    return row;
  }

  /// Inserts one local evidence row and returns it; the queue entry is the
  /// caller's job (direct rejections have none).
  Future<LocalEvidence> _insertEvidence({
    required String jobId,
    required String itemId,
    required Uint8List bytes,
    required String mimeType,
    required String sha256,
    required String state,
    String type = 'PHOTO',
    String? captionEn,
    String? captionAr,
    String? posterBase64,
    int? durationMs,
    String? captureSource,
    String? deviceId,
    int? width,
    int? height,
    String? rejectReason,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    final id = const Uuid().v7();
    final now = DateTime.now();
    await db.customStatement(
      'INSERT INTO evidence_blobs '
      '(evidence_id, job_id, item_id, mime_type, sha256, bytes, state, created_at, '
      'type, caption_en, caption_ar, poster_base64, duration_ms, capture_source, '
      'device_id, width, height, reject_reason'
      '$_scopeColumns) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?'
      '$_scopePlaceholders)',
      [
        id,
        jobId,
        itemId,
        mimeType,
        sha256,
        bytes,
        state,
        now.millisecondsSinceEpoch,
        type,
        captionEn,
        captionAr,
        posterBase64,
        durationMs,
        captureSource,
        deviceId,
        width,
        height,
        rejectReason,
        ..._scopeValues(),
      ],
    );
    return LocalEvidence(
      id: id,
      jobId: jobId,
      itemId: itemId,
      mimeType: mimeType,
      sha256: sha256,
      bytes: bytes,
      state: state,
      createdAt: now,
      type: type,
      captionEn: captionEn,
      captionAr: captionAr,
      posterBase64: posterBase64,
      durationMs: durationMs,
      captureSource: captureSource,
      deviceId: deviceId,
      width: width,
      height: height,
      rejectReason: rejectReason,
    );
  }

  /// Persists a permanent server refusal together with the captured bytes,
  /// so the REJECTED state and its reason survive a restart (TCH-03/REC-11).
  ///
  /// No queue entry is written: the same bytes can never pass a retry, the
  /// technician replaces or deletes the row instead. One row per
  /// (job, item, sha) - a repeated refusal only refreshes the reason.
  Future<LocalEvidence> recordEvidenceRejection({
    required String jobId,
    required String itemId,
    required Uint8List bytes,
    required String mimeType,
    required String sha256,
    required String reason,
    String type = 'PHOTO',
    String? captionEn,
    String? captionAr,
    String? posterBase64,
    int? durationMs,
    String? captureSource,
    String? deviceId,
    int? width,
    int? height,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    final existing = await db
        .customSelect(
          'SELECT evidence_id FROM evidence_blobs '
          '${_where(['job_id = ?', 'item_id = ?', 'sha256 = ?', "state = 'REJECTED'"])}'
          'ORDER BY created_at DESC LIMIT 1',
          variables: _whereVariables([
            Variable.withString(jobId),
            Variable.withString(itemId),
            Variable.withString(sha256),
          ]),
        )
        .get();
    if (existing.isNotEmpty) {
      final id = existing.first.data['evidence_id'] as String;
      await db.customStatement(
        'UPDATE evidence_blobs SET reject_reason = ? '
        'WHERE evidence_id = ?$_scopeAnd',
        [reason, id, ..._scopeArgs()],
      );
      final row = (await evidenceForItem(
        jobId,
        itemId,
      )).where((value) => value.id == id).firstOrNull;
      if (row != null) {
        return row;
      }
    }
    return _insertEvidence(
      jobId: jobId,
      itemId: itemId,
      bytes: bytes,
      mimeType: mimeType,
      sha256: sha256,
      state: 'REJECTED',
      type: type,
      captionEn: captionEn,
      captionAr: captionAr,
      posterBase64: posterBase64,
      durationMs: durationMs,
      captureSource: captureSource,
      deviceId: deviceId,
      width: width,
      height: height,
      rejectReason: reason,
    );
  }

  /// Marks one queued evidence row as permanently refused by the server.
  Future<void> markEvidenceRejected(
    String evidenceId, {
    required String reason,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'UPDATE evidence_blobs SET state = ?, reject_reason = ? '
      'WHERE evidence_id = ?$_scopeAnd',
      ['REJECTED', reason, evidenceId, ..._scopeArgs()],
    );
  }

  /// Drops a persisted refusal after the same bytes were accepted.
  Future<void> clearEvidenceRejection(
    String jobId,
    String itemId,
    String sha256,
  ) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      "DELETE FROM evidence_blobs WHERE state = 'REJECTED' "
      'AND job_id = ? AND item_id = ? AND sha256 = ?$_scopeAnd',
      [jobId, itemId, sha256, ..._scopeArgs()],
    );
  }

  /// The sentinel item id of the locally kept vehicle-cover capture.
  static const String vehicleCoverItemId = '__vehicle_cover__';

  /// Persists a captured-but-unsent vehicle cover and queues its upload
  /// (TCH-03/REC-11). A job has one cover, so a retake replaces the previous
  /// unsent capture instead of stacking rows.
  Future<LocalEvidence> queueVehicleCover({
    required String jobId,
    required Uint8List bytes,
    required String mimeType,
    required String sha256,
    String? capturedAt,
    String? captureSource,
    String? deviceId,
    int? width,
    int? height,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    await deleteVehicleCover(jobId);
    final row = await _insertEvidence(
      jobId: jobId,
      itemId: vehicleCoverItemId,
      bytes: bytes,
      mimeType: mimeType,
      sha256: sha256,
      state: 'PENDING',
      captureSource: captureSource,
      deviceId: deviceId,
      width: width,
      height: height,
    );
    await _queue(
      id: 'evidence-${row.id}',
      jobId: jobId,
      type: 'vehicle_cover',
      payload: {
        'evidenceId': row.id,
        'jobId': jobId,
        'itemId': vehicleCoverItemId,
        'itemCode': vehicleCoverItemId,
        'mime': mimeType,
        'sha256': sha256,
        'type': 'PHOTO',
        'createdAt': capturedAt ?? row.createdAt.toUtc().toIso8601String(),
      },
    );
    return row;
  }

  /// The latest locally kept cover for [jobId]: null once it is on the
  /// server (RECEIVED) or when nothing was captured.
  Future<LocalEvidence?> vehicleCover(String jobId) async {
    await _ensure();
    final rows = await db
        .customSelect(
          'SELECT evidence_id, job_id, item_id, mime_type, sha256, bytes, state, '
          'created_at, type, caption_en, caption_ar, poster_base64, duration_ms, '
          'capture_source, device_id, width, height, reject_reason '
          'FROM evidence_blobs ${_where(['job_id = ?', 'item_id = ?'])}'
          'ORDER BY created_at DESC, evidence_id DESC LIMIT 1',
          variables: _whereVariables([
            Variable.withString(jobId),
            Variable.withString(vehicleCoverItemId),
          ]),
        )
        .get();
    if (rows.isEmpty) {
      return null;
    }
    final row = _localEvidenceOf(rows.first);
    return row.state == 'RECEIVED' ? null : row;
  }

  /// Drops every local cover row of [jobId] (and its queue entry): a retake
  /// replaces the unsent cover, a successful upload discards it.
  Future<void> deleteVehicleCover(String jobId) async {
    final rows = await db
        .customSelect(
          'SELECT evidence_id FROM evidence_blobs '
          '${_where(['job_id = ?', 'item_id = ?'])}',
          variables: _whereVariables([
            Variable.withString(jobId),
            Variable.withString(vehicleCoverItemId),
          ]),
        )
        .get();
    for (final row in rows) {
      final id = row.data['evidence_id'] as String;
      await db.customStatement(
        'DELETE FROM evidence_blobs WHERE evidence_id = ?$_scopeAnd',
        [id, ..._scopeArgs()],
      );
      await db.customStatement(
        'DELETE FROM sync_operations WHERE id = ?$_scopeAnd',
        ['evidence-$id', ..._scopeArgs()],
      );
    }
  }

  Future<List<LocalEvidence>> evidenceForItem(
    String jobId,
    String itemId,
  ) async {
    await _ensure();
    final rows = await db
        .customSelect(
          'SELECT evidence_id, job_id, item_id, mime_type, sha256, bytes, state, '
          'created_at, type, caption_en, caption_ar, poster_base64, duration_ms, '
          'capture_source, device_id, width, height, reject_reason '
          'FROM evidence_blobs ${_where(['job_id = ?', 'item_id = ?'])}'
          'ORDER BY created_at ASC',
          variables: _whereVariables([
            Variable.withString(jobId),
            Variable.withString(itemId),
          ]),
        )
        .get();
    return rows.map(_localEvidenceOf).toList(growable: false);
  }

  LocalEvidence _localEvidenceOf(QueryRow row) => LocalEvidence(
    id: row.data['evidence_id'] as String,
    jobId: row.data['job_id'] as String,
    itemId: row.data['item_id'] as String,
    mimeType: row.data['mime_type'] as String,
    sha256: row.data['sha256'] as String,
    bytes: _blob(row.data['bytes']),
    state: row.data['state'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row.data['created_at'] as int,
    ),
    type: row.data['type'] as String? ?? 'PHOTO',
    captionEn: row.data['caption_en'] as String?,
    captionAr: row.data['caption_ar'] as String?,
    posterBase64: row.data['poster_base64'] as String?,
    durationMs: row.data['duration_ms'] as int?,
    captureSource: row.data['capture_source'] as String?,
    deviceId: row.data['device_id'] as String?,
    width: row.data['width'] as int?,
    height: row.data['height'] as int?,
    rejectReason: row.data['reject_reason'] as String?,
  );

  Future<void> markEvidenceReceived(String evidenceId) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'UPDATE evidence_blobs SET state = ? WHERE evidence_id = ?$_scopeAnd',
      ['RECEIVED', evidenceId, ..._scopeArgs()],
    );
    await removeOperation('evidence-$evidenceId');
  }

  Future<void> saveCleanAssessmentLocally({
    required String jobId,
    required String itemCode,
    required AssessmentRequest request,
    required Map<String, dynamic> assessment,
    String? idempotencyKey,
    bool preserveConflict = true,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.customStatement(
      'INSERT OR REPLACE INTO dynamic_assessments '
      '(job_id, item_code, result_code, score, issue_values_json, '
      'measurements_json, notes_en, notes_ar, client_revision, base_version, '
      'state, data_json, evidence_json, updated_at'
      '$_scopeColumns) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?'
      '$_scopePlaceholders)',
      [
        jobId,
        itemCode,
        request.resultCode,
        request.score,
        jsonEncode(
          request.issueValues
              .map((value) => value.toJson())
              .toList(growable: false),
        ),
        jsonEncode(
          request.measurements
              .map((value) => value.toJson())
              .toList(growable: false),
        ),
        request.notesEn,
        request.notesAr,
        request.clientRevision,
        request.baseVersion,
        'LOCAL_ONLY',
        jsonEncode(assessment),
        jsonEncode(assessment['evidence'] ?? const <dynamic>[]),
        now,
        ..._scopeValues(),
      ],
    );
    final key = idempotencyKey ?? const Uuid().v7();
    final mutation = SyncMutation.fromRequest(
      idempotencyKey: key,
      itemCode: itemCode,
      request: request,
    );
    await _queue(
      id: 'assessment-clean-$jobId-$itemCode',
      jobId: jobId,
      type: 'assessment_clean',
      payload: {
        'jobId': jobId,
        'itemCode': itemCode,
        'clientRevision': request.clientRevision,
        'baseVersion': request.baseVersion,
        'mutation': mutation.toJson(),
      },
      preserveConflict: preserveConflict,
    );
    await _updateCachedChecklistItem(
      jobId,
      itemCode,
      assessment: assessment,
      syncState: 'LOCAL_ONLY',
    );
  }

  Future<void> markCleanAssessmentReceived({
    required String jobId,
    required String itemCode,
    Map<String, dynamic>? assessment,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    if (assessment != null) {
      await db.customStatement(
        'UPDATE dynamic_assessments SET state = ?, data_json = ?, updated_at = ? '
        'WHERE job_id = ? AND item_code = ?$_scopeAnd',
        [
          'RECEIVED',
          jsonEncode(assessment),
          DateTime.now().millisecondsSinceEpoch,
          jobId,
          itemCode,
          ..._scopeArgs(),
        ],
      );
      await _updateCachedChecklistItem(
        jobId,
        itemCode,
        assessment: assessment,
        syncState: 'RECEIVED',
      );
    } else {
      await db.customStatement(
        'UPDATE dynamic_assessments SET state = ?, updated_at = ? '
        'WHERE job_id = ? AND item_code = ?$_scopeAnd',
        [
          'RECEIVED',
          DateTime.now().millisecondsSinceEpoch,
          jobId,
          itemCode,
          ..._scopeArgs(),
        ],
      );
      await _updateCachedChecklistItem(
        jobId,
        itemCode,
        assessment: null,
        syncState: 'RECEIVED',
      );
    }
    await removeOperation('assessment-clean-$jobId-$itemCode');
  }

  Future<void> markCleanAssessmentConflict({
    required String jobId,
    required String itemCode,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'UPDATE dynamic_assessments SET state = ?, updated_at = ? '
      'WHERE job_id = ? AND item_code = ?$_scopeAnd',
      [
        'CONFLICT',
        DateTime.now().millisecondsSinceEpoch,
        jobId,
        itemCode,
        ..._scopeArgs(),
      ],
    );
    await _updateCachedChecklistItem(
      jobId,
      itemCode,
      assessment: null,
      syncState: 'CONFLICT',
    );
  }

  /// Persists one server conflict. T-04: never destroys evidence already
  /// recorded for the same conflict id - a later 409 without a server
  /// payload (or a retry) must not overwrite the in-band server/client
  /// payloads captured earlier. A resolved row keeps its state; only open
  /// rows are refreshed.
  Future<void> recordSyncConflict({
    required String jobId,
    required Conflict conflict,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.customStatement(
      'INSERT INTO sync_conflicts '
      '(id, job_id, item_code, client_revision, server_revision, '
      'server_payload_json, client_payload_json, state, created_at, updated_at'
      '$_scopeColumns) '
      "VALUES (?, ?, ?, ?, ?, ?, ?, 'OPEN', ?, ?$_scopePlaceholders) "
      'ON CONFLICT(id) DO UPDATE SET '
      'server_payload_json = COALESCE('
      'excluded.server_payload_json, sync_conflicts.server_payload_json), '
      'client_payload_json = COALESCE('
      'excluded.client_payload_json, sync_conflicts.client_payload_json), '
      'server_revision = MAX('
      'excluded.server_revision, sync_conflicts.server_revision), '
      'updated_at = excluded.updated_at',
      [
        'conflict-$jobId-${conflict.itemCode}-${conflict.clientRevision}',
        jobId,
        conflict.itemCode,
        conflict.clientRevision,
        conflict.serverRevision,
        conflict.serverPayloadJson,
        conflict.clientPayloadJson,
        now,
        now,
        ..._scopeValues(),
      ],
    );
  }

  Future<List<SyncConflictRecord>> openConflicts({String? jobId}) async {
    await _ensure();
    final filter = _where(<String>[
      "state = 'OPEN'",
      if (jobId != null) 'job_id = ?',
    ]);
    final rows = await db
        .customSelect(
          'SELECT id, job_id, item_code, client_revision, server_revision, '
          'server_payload_json, client_payload_json, state, created_at '
          'FROM sync_conflicts '
          '${filter}ORDER BY created_at ASC',
          variables: _whereVariables(
            jobId == null ? const <Variable>[] : [Variable.withString(jobId)],
          ),
        )
        .get();
    return rows
        .map(
          (row) => SyncConflictRecord(
            id: row.data['id'] as String,
            jobId: row.data['job_id'] as String,
            itemCode: row.data['item_code'] as String,
            clientRevision: row.data['client_revision'] as int,
            serverRevision: row.data['server_revision'] as int,
            serverPayloadJson: row.data['server_payload_json'] as String?,
            clientPayloadJson: row.data['client_payload_json'] as String?,
            state: row.data['state'] as String,
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              row.data['created_at'] as int,
            ),
          ),
        )
        .toList(growable: false);
  }

  /// Marks a conflict resolved and records the audit trail: which option
  /// was chosen ([resolution], e.g. `KEEP_LOCAL` / `USE_SERVER`) and when.
  Future<void> resolveConflict(
    String id, {
    String resolution = 'DISMISSED',
  }) async {
    _requireScopeForWrite();
    await _ensure();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.customStatement(
      'UPDATE sync_conflicts SET state = ?, resolution = ?, resolved_at = ?, '
      'updated_at = ? WHERE id = ?'
      '$_scopeAnd',
      ['RESOLVED', resolution, now, now, id, ..._scopeArgs()],
    );
  }

  /// "Use server" (T6, additive): adopt the served assessment payload
  /// as the local truth (dynamic row + cached checklist item), drop
  /// the queued local operation, and resolve the conflict. A null
  /// server payload means the server has no assessment — the cached
  /// item becomes unanswered. Idempotent: an unknown or
  /// already-resolved id is a no-op.
  Future<void> resolveConflictUseServer(String conflictId) async {
    final conflict = await _openConflictById(conflictId);
    if (conflict == null) {
      return;
    }
    await markCleanAssessmentReceived(
      jobId: conflict.jobId,
      itemCode: conflict.itemCode,
      assessment: _decodePayloadMap(conflict.serverPayloadJson),
    );
    await resolveConflict(conflict.id, resolution: 'USE_SERVER');
  }

  /// "Keep mine" (T6, additive): re-queue the local payload with the
  /// server assessment's version as the new base version (mirrors the
  /// server's own KEEP_LOCAL re-apply), restoring the cached item to
  /// the local value as queued, then resolve the conflict.
  /// Idempotent: an unknown or already-resolved id is a no-op, and
  /// the re-queued mutation carries a deterministic idempotency key.
  /// Throws [StateError] when the conflict carries no local payload.
  Future<void> resolveConflictKeepMine(String conflictId) async {
    final conflict = await _openConflictById(conflictId);
    if (conflict == null) {
      return;
    }
    final clientMap = _decodePayloadMap(conflict.clientPayloadJson);
    final resultCode = (clientMap?['resultCode'] as String?)?.trim() ?? '';
    if (clientMap == null || resultCode.isEmpty) {
      throw StateError('conflict ${conflict.id} has no local payload');
    }
    final serverMap = _decodePayloadMap(conflict.serverPayloadJson);
    // Server insert sets version=0/server_revision=1 and updates
    // increment both, so version == serverRevision - 1 whenever no
    // payload is available (payload present => its version wins).
    final baseVersion =
        (serverMap?['version'] as num?)?.toInt() ??
        (conflict.serverRevision <= 0 ? 0 : conflict.serverRevision - 1);
    final request = AssessmentRequest(
      baseVersion: baseVersion,
      clientRevision: DateTime.now().millisecondsSinceEpoch,
      resultCode: resultCode,
      score: (clientMap['score'] as num?)?.toInt(),
      severityCode: clientMap['severityCode'] as String?,
      notesEn: clientMap['notesEn'] as String?,
      notesAr: clientMap['notesAr'] as String?,
      reasonCode: clientMap['reasonCode'] as String?,
      scoreOverrideReason: clientMap['scoreOverrideReason'] as String?,
      issueValues: _issueValuesOf(clientMap['issueValues']),
      measurements: _measurementsOf(clientMap['measurements']),
    );
    final localAssessment =
        await _localAssessmentMap(conflict.jobId, conflict.itemCode) ??
        _assessmentMapFromRequest(conflict.itemCode, request);
    await saveCleanAssessmentLocally(
      jobId: conflict.jobId,
      itemCode: conflict.itemCode,
      request: request,
      assessment: localAssessment,
      idempotencyKey: 'resolve-keep-${conflict.id}',
      preserveConflict: false,
    );
    await resolveConflict(conflict.id, resolution: 'KEEP_LOCAL');
  }

  Future<SyncConflictRecord?> _openConflictById(String id) async {
    for (final conflict in await openConflicts()) {
      if (conflict.id == id) {
        return conflict;
      }
    }
    return null;
  }

  Map<String, dynamic>? _decodePayloadMap(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(text);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on Object {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _localAssessmentMap(
    String jobId,
    String itemCode,
  ) async {
    await _ensure();
    final rows = await db
        .customSelect(
          'SELECT data_json FROM dynamic_assessments '
          'WHERE job_id = ? AND item_code = ?$_scopeAnd',
          variables: [
            Variable.withString(jobId),
            Variable.withString(itemCode),
            ..._scopeVariables(),
          ],
        )
        .get();
    if (rows.isEmpty) {
      return null;
    }
    return _decodePayloadMap(rows.first.data['data_json'] as String?);
  }

  List<IssueValue> _issueValuesOf(Object? raw) => raw is List
      ? raw
            .whereType<Map>()
            .map((m) => IssueValue.fromJson(Map<String, dynamic>.from(m)))
            .toList(growable: false)
      : const <IssueValue>[];

  List<Measurement> _measurementsOf(Object? raw) => raw is List
      ? raw
            .whereType<Map>()
            .map((m) => Measurement.fromJson(Map<String, dynamic>.from(m)))
            .toList(growable: false)
      : const <Measurement>[];

  /// Fallback assessment map when no local row survives (defensive;
  /// Assessment.fromJson tolerates the missing optional fields).
  Map<String, dynamic> _assessmentMapFromRequest(
    String itemCode,
    AssessmentRequest request,
  ) => <String, dynamic>{
    'itemCode': itemCode,
    'resultCode': request.resultCode,
    'severityCode': request.severityCode,
    'score': request.score,
    'notesEn': request.notesEn,
    'notesAr': request.notesAr,
    'reasonCode': request.reasonCode,
    'scoreOverrideReason': request.scoreOverrideReason,
    'issueValues': request.issueValues
        .map((value) => value.toJson())
        .toList(growable: false),
    'measurements': request.measurements
        .map((value) => value.toJson())
        .toList(growable: false),
    'evidence': const <dynamic>[],
  };

  // ------------------------------------------------------- local job creates
  //
  // JC-05: a job created offline lives in `offline_jobs` until replay; its
  // `job_create` op and every dependent op (assessments/evidence) reference
  // the local id. On success the server id is mapped back into the local job
  // and its dependents; on a permanent rejection nothing is deleted.

  /// Saves [payload] (the POST /technician/jobs body) as a local job and
  /// queues its `job_create` replay op. Returns the stored row.
  Future<LocalJob> createLocalJob(
    Map<String, dynamic> payload, {
    String? localId,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    final id = localId ?? const Uuid().v7();
    final now = DateTime.now();
    await db.customStatement(
      'INSERT INTO offline_jobs '
      '(local_id, payload_json, state, created_at$_scopeColumns) '
      'VALUES (?, ?, ?, ?$_scopePlaceholders)',
      [
        id,
        jsonEncode(payload),
        LocalJobState.local,
        now.millisecondsSinceEpoch,
        ..._scopeValues(),
      ],
    );
    await _queue(
      id: jobCreateOpId(id),
      jobId: id,
      type: 'job_create',
      payload: {'localId': id, 'job': payload},
    );
    return LocalJob(
      localId: id,
      payload: payload,
      state: LocalJobState.local,
      createdAt: now,
    );
  }

  static String jobCreateOpId(String localId) => 'job-create-$localId';

  /// Every locally created job in the active scope, oldest first.
  Future<List<LocalJob>> localJobs() async {
    await _ensure();
    final rows = await db
        .customSelect(
          'SELECT local_id, payload_json, state, server_job_id, '
          'server_reference, reject_reason, created_at FROM offline_jobs '
          '${_where(const <String>[])}ORDER BY created_at ASC',
          variables: _whereVariables(const <Variable>[]),
        )
        .get();
    return rows.map(_localJobOf).toList(growable: false);
  }

  Future<LocalJob?> localJob(String localId) async {
    await _ensure();
    final rows = await db
        .customSelect(
          'SELECT local_id, payload_json, state, server_job_id, '
          'server_reference, reject_reason, created_at FROM offline_jobs '
          '${_where(['local_id = ?'])}',
          variables: _whereVariables([Variable.withString(localId)]),
        )
        .get();
    return rows.isEmpty ? null : _localJobOf(rows.first);
  }

  /// Local ids whose create has not succeeded yet: their dependent ops are
  /// held (never sent) until the create does.
  Future<Set<String>> unsyncedLocalJobIds() async {
    await _ensure();
    final rows = await db
        .customSelect(
          'SELECT local_id FROM offline_jobs '
          '${_where(['state != ?'])}',
          variables: _whereVariables([
            Variable.withString(LocalJobState.synced),
          ]),
        )
        .get();
    return rows.map((row) => row.data['local_id'] as String).toSet();
  }

  Future<void> markLocalJobSyncing(String localId) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'UPDATE offline_jobs SET state = ? WHERE local_id = ?$_scopeAnd',
      [LocalJobState.syncing, localId, ..._scopeArgs()],
    );
  }

  /// A replay attempt failed for a retryable reason (network/5xx): the job
  /// goes back to LOCAL so the next drain retries it.
  Future<void> markLocalJobPending(String localId) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'UPDATE offline_jobs SET state = ? '
      'WHERE local_id = ? AND state = ?$_scopeAnd',
      [LocalJobState.local, localId, LocalJobState.syncing, ..._scopeArgs()],
    );
  }

  /// The server created (or idempotently replayed) the job: records the
  /// server id/reference on the local job, rewrites every dependent local
  /// reference to the server id and drops the completed create op.
  ///
  /// Idempotent: re-running after a crash between the steps is a no-op for
  /// the already remapped rows.
  Future<void> markLocalJobSynced({
    required String localId,
    required String serverJobId,
    required String serverReference,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'UPDATE offline_jobs SET state = ?, server_job_id = ?, '
      'server_reference = ? WHERE local_id = ?$_scopeAnd',
      [
        LocalJobState.synced,
        serverJobId,
        serverReference,
        localId,
        ..._scopeArgs(),
      ],
    );
    await _remapJobReferences(localId, serverJobId);
    await removeOperation(jobCreateOpId(localId));
  }

  /// Rewrites `local_id` to the server id in every row a dependent replay
  /// reads: the op row and its payload `jobId` (dispatch reads the payload),
  /// evidence blobs, saved assessments and cached guide content.
  ///
  /// Not remapped on purpose: `local_store` cache keys embed the id in the
  /// key string (the checklist is re-fetched from the server under the
  /// server id after sync) and `sync_conflicts` cannot exist before the job
  /// does server-side.
  Future<void> _remapJobReferences(String localId, String serverJobId) async {
    final ops = await db
        .customSelect(
          'SELECT id, operation_type, payload FROM sync_operations '
          "WHERE job_id = ? AND operation_type != 'job_create'$_scopeAnd",
          variables: [Variable.withString(localId), ..._scopeVariables()],
        )
        .get();
    for (final row in ops) {
      final payload =
          jsonDecode(row.data['payload'] as String) as Map<String, dynamic>;
      if (payload.containsKey('jobId')) {
        payload['jobId'] = serverJobId;
      }
      final opId = row.data['id'] as String;
      // Assessment op ids embed the job id; the completion path removes the
      // op by that derived id, so it must follow the remap too.
      final itemCode = payload['itemCode'] as String?;
      final nextOpId =
          row.data['operation_type'] == 'assessment_clean' && itemCode != null
          ? 'assessment-clean-$serverJobId-$itemCode'
          : opId;
      await db.customStatement(
        'UPDATE sync_operations SET id = ?, job_id = ?, payload = ? '
        'WHERE id = ?$_scopeAnd',
        [nextOpId, serverJobId, jsonEncode(payload), opId, ..._scopeArgs()],
      );
    }
    for (final table in const <String>[
      'evidence_blobs',
      'dynamic_assessments',
      'guide_blobs',
    ]) {
      await db.customStatement(
        'UPDATE $table SET job_id = ? WHERE job_id = ?$_scopeAnd',
        [serverJobId, localId, ..._scopeArgs()],
      );
    }
  }

  /// The server permanently rejected the create (validation, disabled
  /// toggle, suspended organisation, ...): the op is REJECTED and both the
  /// local job and its payload are retained for edit/retry.
  Future<void> markLocalJobRejected({
    required String localId,
    required String reason,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'UPDATE offline_jobs SET state = ?, reject_reason = ? '
      'WHERE local_id = ?$_scopeAnd',
      [LocalJobState.rejected, reason, localId, ..._scopeArgs()],
    );
    await setOperationState(jobCreateOpId(localId), 'REJECTED', error: reason);
  }

  /// Re-queues every rejected local job in the active scope (e.g. after the
  /// organisation was reactivated or the branch toggle re-enabled). The op
  /// keeps its original `created_at`, so the create still replays ahead of
  /// the dependents it holds. Returns how many were re-queued.
  Future<int> retryRejectedJobCreates() async {
    _requireScopeForWrite();
    await _ensure();
    final rows = await db
        .customSelect(
          'SELECT local_id FROM offline_jobs '
          '${_where(['state = ?'])}',
          variables: _whereVariables([
            Variable.withString(LocalJobState.rejected),
          ]),
        )
        .get();
    for (final row in rows) {
      final localId = row.data['local_id'] as String;
      await db.customStatement(
        'UPDATE offline_jobs SET state = ? WHERE local_id = ?$_scopeAnd',
        [LocalJobState.local, localId, ..._scopeArgs()],
      );
      await db.customStatement(
        "UPDATE sync_operations SET state = 'PENDING', last_error = NULL "
        'WHERE id = ?$_scopeAnd',
        [jobCreateOpId(localId), ..._scopeArgs()],
      );
    }
    return rows.length;
  }

  LocalJob _localJobOf(QueryRow row) => LocalJob(
    localId: row.data['local_id'] as String,
    payload:
        jsonDecode(row.data['payload_json'] as String) as Map<String, dynamic>,
    state: row.data['state'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row.data['created_at'] as int,
    ),
    serverJobId: row.data['server_job_id'] as String?,
    serverReference: row.data['server_reference'] as String?,
    rejectReason: row.data['reject_reason'] as String?,
  );

  Future<SyncQueueStatus> syncQueueStatus() async {
    await _ensure();
    final operations = await db
        .customSelect(
          'SELECT '
          "SUM(CASE WHEN state IN ('PENDING', 'SYNCING') THEN 1 ELSE 0 END) AS pending, "
          "SUM(CASE WHEN state = 'FAILED' THEN 1 ELSE 0 END) AS failed, "
          "SUM(CASE WHEN state = 'CONFLICT' THEN 1 ELSE 0 END) AS conflicts, "
          "SUM(CASE WHEN state = 'REJECTED' THEN 1 ELSE 0 END) AS rejected "
          'FROM sync_operations ${_where(const <String>[])}',
          variables: _whereVariables(const <Variable>[]),
        )
        .get();
    final data = operations.first.data;
    return SyncQueueStatus(
      pending: (data['pending'] as int?) ?? 0,
      failed: (data['failed'] as int?) ?? 0,
      conflicts: (data['conflicts'] as int?) ?? 0,
      rejected: (data['rejected'] as int?) ?? 0,
    );
  }

  Future<List<SyncOperation>> pendingOperations({String? jobId}) async {
    await _ensure();
    final filter = _where(<String>[if (jobId != null) 'job_id = ?']);
    final rows = await db
        .customSelect(
          'SELECT id, job_id, operation_type, payload, state, attempts, last_error, created_at, next_attempt_at '
          'FROM sync_operations '
          '${filter}ORDER BY created_at ASC',
          variables: _whereVariables(
            jobId == null ? const <Variable>[] : [Variable.withString(jobId)],
          ),
        )
        .get();
    return rows
        .map(
          (row) => SyncOperation(
            id: row.data['id'] as String,
            jobId: row.data['job_id'] as String,
            type: row.data['operation_type'] as String,
            payload: jsonDecode(
              row.data['payload'] as String,
            ) as Map<String, dynamic>,
            state: row.data['state'] as String,
            attempts: row.data['attempts'] as int,
            lastError: row.data['last_error'] as String?,
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              row.data['created_at'] as int,
            ),
            nextAttemptAt: row.data['next_attempt_at'] == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(
                    row.data['next_attempt_at'] as int,
                  ),
          ),
        )
        .toList(growable: false);
  }

  Future<int> pendingCount() async {
    await _ensure();
    final filter = _where(<String>[
      "state IN ('PENDING', 'FAILED', 'SYNCING', 'CONFLICT', 'REJECTED')",
    ]);
    final rows = await db
        .customSelect(
          'SELECT COUNT(*) AS total FROM sync_operations $filter',
          variables: _whereVariables(const <Variable>[]),
        )
        .get();
    return rows.first.data['total'] as int;
  }

  /// Updates one queued operation. Every explicit state change reschedules:
  /// pass [nextAttemptAt] for a backoff deadline, omit it to retry now
  /// (manual retry, conflict resolution, in-flight attempt).
  Future<void> setOperationState(
    String id,
    String state, {
    String? error,
    int? attempts,
    DateTime? nextAttemptAt,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'UPDATE sync_operations SET state = ?, last_error = ?, '
      'attempts = COALESCE(?, attempts), next_attempt_at = ?, updated_at = ? '
      'WHERE id = ?'
      '$_scopeAnd',
      [
        state,
        error,
        attempts,
        nextAttemptAt?.millisecondsSinceEpoch,
        DateTime.now().millisecondsSinceEpoch,
        id,
        ..._scopeArgs(),
      ],
    );
  }

  Future<void> removeOperation(String id) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'DELETE FROM sync_operations WHERE id = ?$_scopeAnd',
      [id, ..._scopeArgs()],
    );
  }

  Future<void> _queue({
    required String id,
    required String jobId,
    required String type,
    required Map<String, dynamic> payload,
    bool preserveConflict = true,
  }) async {
    _requireScopeForWrite();
    await _ensure();
    final now = DateTime.now().millisecondsSinceEpoch;
    // T-04 state-machine guard: re-saving an item must never reset an
    // unresolved CONFLICT operation back to PENDING (that would silently
    // replay it and could overwrite the preserved conflict payloads). The
    // payload still follows the latest local edit; attempts, error and the
    // backoff deadline stay. Conflict resolution explicitly passes
    // [preserveConflict] = false to re-queue the chosen local payload.
    final conflictGuard = preserveConflict
        ? "sync_operations.state = 'CONFLICT'"
        : '0';
    await db.customStatement(
      'INSERT INTO sync_operations '
      '(id, job_id, operation_type, payload, state, attempts, last_error, created_at, updated_at'
      '$_scopeColumns) '
      "VALUES (?, ?, ?, ?, 'PENDING', 0, NULL, ?, ?$_scopePlaceholders) "
      'ON CONFLICT(id) DO UPDATE SET '
      'payload = excluded.payload, updated_at = excluded.updated_at, '
      'state = CASE WHEN $conflictGuard '
      'THEN sync_operations.state ELSE excluded.state END, '
      'attempts = CASE WHEN $conflictGuard '
      'THEN sync_operations.attempts ELSE excluded.attempts END, '
      'last_error = CASE WHEN $conflictGuard '
      'THEN sync_operations.last_error ELSE excluded.last_error END, '
      'next_attempt_at = CASE WHEN $conflictGuard '
      'THEN sync_operations.next_attempt_at ELSE excluded.next_attempt_at END',
      [id, jobId, type, jsonEncode(payload), now, now, ..._scopeValues()],
    );
  }

  Future<void> _updateCachedChecklistItem(
    String jobId,
    String itemCode, {
    required Map<String, dynamic>? assessment,
    required String syncState,
  }) async {
    final raw = await _get('clean_checklist:$jobId');
    if (raw == null) {
      return;
    }
    final checklist = jsonDecode(raw) as Map<String, dynamic>;
    final items = checklist['items'] as List<dynamic>? ?? <dynamic>[];
    for (final value in items) {
      final item = value as Map<String, dynamic>;
      if (item['itemCode'] == itemCode ||
          item['inspectionItemId'] == itemCode) {
        item['assessment'] = assessment;
        item['syncState'] = syncState;
        break;
      }
    }
    await _put('clean_checklist:$jobId', jsonEncode(checklist));
  }

  Future<void> _put(String key, String value) async {
    _requireScopeForWrite();
    await _ensure();
    await db.customStatement(
      'INSERT OR REPLACE INTO local_store (key, value, updated_at'
      '$_scopeColumns) '
      'VALUES (?, ?, ?$_scopePlaceholders)',
      [key, value, DateTime.now().millisecondsSinceEpoch, ..._scopeValues()],
    );
  }

  Future<String?> _get(String key) async {
    await _ensure();
    final rows = await db
        .customSelect(
          'SELECT value FROM local_store WHERE key = ?$_scopeAnd',
          variables: [Variable.withString(key), ..._scopeVariables()],
        )
        .get();
    return rows.isEmpty ? null : rows.first.data['value'] as String;
  }

  Uint8List _blob(Object? value) {
    if (value is Uint8List) {
      return value;
    }
    if (value is List<int>) {
      return Uint8List.fromList(value);
    }
    return Uint8List(0);
  }
}

class DriftOfflineStore extends OfflineStore {
  DriftOfflineStore() : super(OfflineDatabase.production());
}
