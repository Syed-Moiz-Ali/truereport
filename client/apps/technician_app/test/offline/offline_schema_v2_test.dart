/// M1-11: Drift schema v1 -> v2 migration on a real SQLite database.
///
/// The v1 fixture is a frozen snapshot of the shipped v1 schema (the old
/// `OfflineDatabase.onCreate` DDL plus the evidence columns the store added
/// at open). The database is opened with `user_version = 1`, so the first
/// query runs drift's `onUpgrade` exactly like a device upgrading the app.
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/offline/offline_database.dart';

/// Frozen v1 schema - never edit to "keep it in sync": v1 is history.
const List<String> _v1Schema = <String>[
  'CREATE TABLE local_store ('
      'key TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL, '
      'updated_at INTEGER NOT NULL)',
  'CREATE TABLE sync_operations ('
      'id TEXT PRIMARY KEY NOT NULL, job_id TEXT NOT NULL, '
      'operation_type TEXT NOT NULL, payload TEXT NOT NULL, '
      'state TEXT NOT NULL, attempts INTEGER NOT NULL DEFAULT 0, '
      'last_error TEXT, created_at INTEGER NOT NULL, '
      'updated_at INTEGER NOT NULL)',
  'CREATE TABLE evidence_blobs ('
      'evidence_id TEXT PRIMARY KEY NOT NULL, job_id TEXT NOT NULL, '
      'item_id TEXT NOT NULL, mime_type TEXT NOT NULL, sha256 TEXT NOT NULL, '
      'bytes BLOB NOT NULL, state TEXT NOT NULL, created_at INTEGER NOT NULL, '
      "type TEXT NOT NULL DEFAULT 'PHOTO', caption_en TEXT, caption_ar TEXT, "
      'poster_base64 TEXT, duration_ms INTEGER, capture_source TEXT, '
      'device_id TEXT, width INTEGER, height INTEGER)',
  'CREATE TABLE guide_blobs ('
      'job_id TEXT NOT NULL, item_id TEXT NOT NULL, '
      'content_type TEXT NOT NULL, bytes BLOB NOT NULL, '
      'PRIMARY KEY (job_id, item_id))',
  'CREATE TABLE dynamic_assessments ('
      'job_id TEXT NOT NULL, item_code TEXT NOT NULL, result_code TEXT, '
      'score INTEGER, issue_values_json TEXT, measurements_json TEXT, '
      'notes_en TEXT, notes_ar TEXT, client_revision INTEGER NOT NULL, '
      'base_version INTEGER NOT NULL, state TEXT NOT NULL, data_json TEXT, '
      'evidence_json TEXT, updated_at INTEGER NOT NULL, '
      'PRIMARY KEY (job_id, item_code))',
  'CREATE TABLE sync_conflicts ('
      'id TEXT PRIMARY KEY NOT NULL, job_id TEXT NOT NULL, '
      'item_code TEXT NOT NULL, client_revision INTEGER NOT NULL, '
      'server_revision INTEGER NOT NULL, server_payload_json TEXT, '
      'client_payload_json TEXT, state TEXT NOT NULL, '
      'created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
  'CREATE INDEX sync_operations_job ON sync_operations (job_id, state)',
  'CREATE INDEX evidence_blobs_item ON evidence_blobs (job_id, item_id)',
  'CREATE INDEX sync_conflicts_job ON sync_conflicts (job_id, state)',
];

/// One row per v1 table, so the migration test can prove nothing is lost.
const List<String> _v1Rows = <String>[
  "INSERT INTO local_store (key, value, updated_at) "
      "VALUES ('clean_checklist:job-1', '{\"cached\":true}', 11)",
  "INSERT INTO sync_operations "
      "(id, job_id, operation_type, payload, state, attempts, last_error, "
      "created_at, updated_at) VALUES "
      "('assessment-clean-job-1-item-a', 'job-1', 'assessment_clean', "
      "'{\"itemCode\":\"item-a\"}', 'PENDING', 0, NULL, 12, 12)",
  "INSERT INTO evidence_blobs "
      "(evidence_id, job_id, item_id, mime_type, sha256, bytes, state, "
      "created_at) VALUES "
      "('ev-1', 'job-1', 'item-a', 'image/jpeg', 'sha', X'0102', 'PENDING', 13)",
  "INSERT INTO guide_blobs (job_id, item_id, content_type, bytes) "
      "VALUES ('job-1', 'item-a', 'image/png', X'00')",
  "INSERT INTO dynamic_assessments "
      "(job_id, item_code, result_code, client_revision, base_version, state, "
      "updated_at) VALUES ('job-1', 'item-a', 'PASS', 1, 0, 'LOCAL_ONLY', 14)",
  "INSERT INTO sync_conflicts "
      "(id, job_id, item_code, client_revision, server_revision, state, "
      "created_at, updated_at) VALUES "
      "('conflict-1', 'job-1', 'item-a', 1, 2, 'OPEN', 15, 15)",
];

OfflineDatabase _seededV1Database() => OfflineDatabase(
  NativeDatabase.memory(
    setup: (raw) {
      for (final ddl in _v1Schema) {
        raw.execute(ddl);
      }
      for (final sql in _v1Rows) {
        raw.execute(sql);
      }
      raw.execute('PRAGMA user_version = 1');
    },
  ),
);

Future<int> _userVersion(OfflineDatabase db) async {
  final row = await db.customSelect('PRAGMA user_version').getSingle();
  return row.data['user_version'] as int;
}

Future<int> _count(OfflineDatabase db, String table) async {
  final row = await db
      .customSelect('SELECT COUNT(*) AS c FROM $table')
      .getSingle();
  return row.data['c'] as int;
}

Future<Set<String>> _columns(OfflineDatabase db, String table) async {
  final info = await db.customSelect('PRAGMA table_info($table)').get();
  return info.map((row) => row.data['name'] as String).toSet();
}

void main() {
  test(
    'v1 -> v2 bumps the version and adds scoped columns everywhere',
    () async {
      final db = _seededV1Database();
      addTearDown(db.close);

      expect(await _userVersion(db), 2);

      for (final table in offlineScopedTables) {
        final columns = await _columns(db, table);
        for (final column in offlineScopeColumns) {
          expect(
            columns,
            contains(column),
            reason: '$table is missing $column',
          );
        }
      }
      expect(
        await _columns(db, 'offline_meta'),
        containsAll(<String>['key', 'value']),
      );
    },
  );

  test('v1 rows survive the migration untouched (queue included)', () async {
    final db = _seededV1Database();
    addTearDown(db.close);

    // Force the migration, then check every table kept its row.
    await _userVersion(db);
    expect(await _count(db, 'local_store'), 1);
    expect(await _count(db, 'sync_operations'), 1);
    expect(await _count(db, 'evidence_blobs'), 1);
    expect(await _count(db, 'guide_blobs'), 1);
    expect(await _count(db, 'dynamic_assessments'), 1);
    expect(await _count(db, 'sync_conflicts'), 1);
    expect(await _count(db, 'offline_jobs'), 0);

    final op = await db
        .customSelect(
          'SELECT id, state, organisation_id, workshop_id, user_id '
          'FROM sync_operations',
        )
        .getSingle();
    expect(op.data['id'], 'assessment-clean-job-1-item-a');
    expect(op.data['state'], 'PENDING');
    // Unattributable until a sign-in adopts them (Q70, documented).
    expect(op.data['organisation_id'], isNull);
    expect(op.data['workshop_id'], isNull);
    expect(op.data['user_id'], isNull);

    final cached = await db
        .customSelect(
          "SELECT value FROM local_store WHERE key = 'clean_checklist:job-1'",
        )
        .getSingle();
    expect(cached.data['value'], '{"cached":true}');
  });

  test(
    'migrated v1 schema matches a fresh v2 schema column-for-column',
    () async {
      final migrated = _seededV1Database();
      addTearDown(migrated.close);
      final fresh = OfflineDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);

      await _userVersion(migrated);
      await _userVersion(fresh);
      for (final table in offlineScopedTables) {
        expect(
          await _columns(migrated, table),
          await _columns(fresh, table),
          reason: 'migrated $table must equal fresh v2 $table',
        );
      }
    },
  );

  test('scope indexes exist after migration', () async {
    final db = _seededV1Database();
    addTearDown(db.close);
    await _userVersion(db);
    final indexes = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    final names = indexes.map((row) => row.data['name']).toSet();
    expect(names, contains('sync_operations_scope'));
    expect(names, contains('evidence_blobs_scope'));
    expect(names, contains('dynamic_assessments_scope'));
    expect(names, contains('sync_conflicts_scope'));
    expect(names, contains('offline_jobs_scope'));
  });
}
