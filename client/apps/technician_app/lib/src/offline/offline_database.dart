import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:technician_app/src/offline/offline_database_key.dart';
import 'package:technician_app/src/offline/offline_database_security.dart';

/// M1-11: the tenant columns carried by every offline table in schema v2.
///
/// They are nullable on purpose: the v1→v2 migration cannot know which
/// account wrote the legacy rows, so they stay NULL until the first
/// signed-in session adopts them (`OfflineStore.bindScope`, single-user
/// device assumption per M1 spec §I; Q70 documented in open-questions.md).
const List<String> offlineScopeColumns = <String>[
  'organisation_id',
  'workshop_id',
  'user_id',
];

/// Every offline table carrying [offlineScopeColumns] (M1-11).
const List<String> offlineScopedTables = <String>[
  'local_store',
  'sync_operations',
  'evidence_blobs',
  'guide_blobs',
  'dynamic_assessments',
  'sync_conflicts',
  'offline_jobs',
];

/// Locally created jobs and their server id mapping (M1-11 schema
/// groundwork for JC-05, exactly the columns of technician-job-creation.md
/// §2.4). No Dart code reads it yet: JC-05 builds create/replay on it.
const String offlineJobsTableDdl =
    'CREATE TABLE IF NOT EXISTS offline_jobs ('
    'local_id TEXT PRIMARY KEY NOT NULL, '
    'organisation_id TEXT, '
    'workshop_id TEXT, '
    'user_id TEXT, '
    'payload_json TEXT NOT NULL, '
    'state TEXT NOT NULL, '
    'server_job_id TEXT, '
    'server_reference TEXT, '
    'reject_reason TEXT, '
    'created_at INTEGER NOT NULL)';

/// Device-level bookkeeping that is NOT account data and therefore
/// survives the sign-out wipe (the bound-account marker that decides
/// whether an account change wipes).
const String offlineMetaTableDdl =
    'CREATE TABLE IF NOT EXISTS offline_meta ('
    'key TEXT PRIMARY KEY NOT NULL, '
    'value TEXT NOT NULL)';

/// Scope indexes, one map entry per table (DDL shared with the store).
const Map<String, String> offlineScopeIndexes = <String, String>{
  'sync_operations':
      'CREATE INDEX IF NOT EXISTS sync_operations_scope '
      'ON sync_operations (organisation_id, workshop_id, user_id, state)',
  'evidence_blobs':
      'CREATE INDEX IF NOT EXISTS evidence_blobs_scope '
      'ON evidence_blobs (organisation_id, workshop_id, user_id)',
  'dynamic_assessments':
      'CREATE INDEX IF NOT EXISTS dynamic_assessments_scope '
      'ON dynamic_assessments (organisation_id, workshop_id, user_id)',
  'sync_conflicts':
      'CREATE INDEX IF NOT EXISTS sync_conflicts_scope '
      'ON sync_conflicts (organisation_id, workshop_id, user_id)',
  'offline_jobs':
      'CREATE INDEX IF NOT EXISTS offline_jobs_scope '
      'ON offline_jobs (organisation_id, workshop_id, user_id, state)',
};

class OfflineDatabase extends GeneratedDatabase {
  OfflineDatabase(super.executor);

  factory OfflineDatabase.production({
    OfflineKeyStore? keyStore,
    Future<String> Function()? documentsDirectoryPath,
  }) => OfflineDatabase(
    DatabaseConnection.delayed(
      _openProduction(
        keyStore: keyStore ?? SecureOfflineKeyStore(),
        documentsDirectoryPath:
            documentsDirectoryPath ?? _documentsDirectoryPath,
      ),
    ),
  );

  static const String databaseName = 'truereport_offline';

  static Future<String> _documentsDirectoryPath() async =>
      (await getApplicationDocumentsDirectory()).path;

  /// REC-03/OFF-01: opens the offline database encrypted on native targets.
  ///
  /// The SQLCipher key comes from platform secure storage and is issued as
  /// `PRAGMA key` before any read (drift's setup hook runs before schema
  /// access). A pre-existing plaintext database is converted and verified
  /// first (`prepareOfflineDatabaseSecurity`). The web build has no SQLCipher:
  /// it keeps drift's browser storage and logs the documented residual.
  static Future<DatabaseConnection> _openProduction({
    required OfflineKeyStore keyStore,
    required Future<String> Function() documentsDirectoryPath,
  }) async {
    final security = await prepareOfflineDatabaseSecurity(
      databaseName: databaseName,
      keyStore: keyStore,
      documentsDirectoryPath: documentsDirectoryPath,
    );
    final key = security.key;
    return driftDatabase(
      name: databaseName,
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
      native: DriftNativeOptions(
        databasePath: () async => security.databasePath,
        setup: key == null
            ? null
            : (db) => db.execute(offlineDatabaseKeyPragma(key)),
      ),
    );
  }

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  /// v2 (M1-11): tenant scope columns on every offline table + the
  /// `offline_jobs`/`offline_meta` tables. The schema stays hand-written SQL
  /// (Q134): the store is 800+ lines of ad-hoc SQL with 500+ tests pinning
  /// its behaviour, so typed drift tables would be a behaviour-risk rewrite
  /// with no user-visible gain.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await customStatement(
        'CREATE TABLE IF NOT EXISTS local_store ('
        'key TEXT PRIMARY KEY NOT NULL, '
        'value TEXT NOT NULL, '
        'updated_at INTEGER NOT NULL, '
        'organisation_id TEXT, '
        'workshop_id TEXT, '
        'user_id TEXT)',
      );
      await customStatement(
        'CREATE TABLE IF NOT EXISTS sync_operations ('
        'id TEXT PRIMARY KEY NOT NULL, '
        'job_id TEXT NOT NULL, '
        'operation_type TEXT NOT NULL, '
        'payload TEXT NOT NULL, '
        'state TEXT NOT NULL, '
        'attempts INTEGER NOT NULL DEFAULT 0, '
        'last_error TEXT, '
        'created_at INTEGER NOT NULL, '
        'updated_at INTEGER NOT NULL, '
        'organisation_id TEXT, '
        'workshop_id TEXT, '
        'user_id TEXT)',
      );
      await customStatement(
        'CREATE TABLE IF NOT EXISTS evidence_blobs ('
        'evidence_id TEXT PRIMARY KEY NOT NULL, '
        'job_id TEXT NOT NULL, '
        'item_id TEXT NOT NULL, '
        'mime_type TEXT NOT NULL, '
        'sha256 TEXT NOT NULL, '
        'bytes BLOB NOT NULL, '
        'state TEXT NOT NULL, '
        'created_at INTEGER NOT NULL, '
        'type TEXT NOT NULL DEFAULT \'PHOTO\', '
        'caption_en TEXT, '
        'caption_ar TEXT, '
        'poster_base64 TEXT, '
        'duration_ms INTEGER, '
        'capture_source TEXT, '
        'device_id TEXT, '
        'width INTEGER, '
        'height INTEGER, '
        'organisation_id TEXT, '
        'workshop_id TEXT, '
        'user_id TEXT)',
      );
      await customStatement(
        'CREATE TABLE IF NOT EXISTS guide_blobs ('
        'job_id TEXT NOT NULL, '
        'item_id TEXT NOT NULL, '
        'content_type TEXT NOT NULL, '
        'bytes BLOB NOT NULL, '
        'organisation_id TEXT, '
        'workshop_id TEXT, '
        'user_id TEXT, '
        'PRIMARY KEY (job_id, item_id))',
      );
      await customStatement(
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
        'organisation_id TEXT, '
        'workshop_id TEXT, '
        'user_id TEXT, '
        'PRIMARY KEY (job_id, item_code))',
      );
      await customStatement(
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
        'updated_at INTEGER NOT NULL, '
        'organisation_id TEXT, '
        'workshop_id TEXT, '
        'user_id TEXT)',
      );
      await customStatement(offlineJobsTableDdl);
      await customStatement(offlineMetaTableDdl);
      await customStatement(
        'CREATE INDEX IF NOT EXISTS sync_operations_job '
        'ON sync_operations (job_id, state)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS evidence_blobs_item '
        'ON evidence_blobs (job_id, item_id)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS sync_conflicts_job '
        'ON sync_conflicts (job_id, state)',
      );
      for (final ddl in offlineScopeIndexes.values) {
        await customStatement(ddl);
      }
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await _migrateV1ToV2();
      }
    },
  );

  /// v1→v2 (M1-11): additive only. Every legacy row is preserved with NULL
  /// scope columns (never silently deleted: the queue is retained for
  /// management-controlled recovery per the 2026-12-16 decision); the first
  /// signed-in session adopts them through `OfflineStore.bindScope`.
  Future<void> _migrateV1ToV2() async {
    for (final table in offlineScopedTables) {
      if (!await _tableExists(table)) continue;
      for (final column in offlineScopeColumns) {
        await _addColumnIfMissing(table, column);
      }
    }
    await customStatement(offlineJobsTableDdl);
    await customStatement(offlineMetaTableDdl);
    for (final entry in offlineScopeIndexes.entries) {
      if (await _tableExists(entry.key)) {
        await customStatement(entry.value);
      }
    }
  }

  Future<bool> _tableExists(String table) async {
    final rows = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString(table)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<void> _addColumnIfMissing(String table, String column) async {
    final info = await customSelect('PRAGMA table_info($table)').get();
    if (info.any((row) => row.data['name'] == column)) return;
    await customStatement('ALTER TABLE $table ADD COLUMN $column TEXT');
  }
}
