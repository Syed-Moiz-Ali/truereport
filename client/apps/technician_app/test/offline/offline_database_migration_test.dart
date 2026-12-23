import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:technician_app/src/offline/offline_database_key.dart';
import 'package:technician_app/src/offline/offline_database_migrator.dart';

/// Plaintext fixture shaped like the real offline schema: the unsynced queue
/// and the evidence blob must both survive the migration.
void _seedPlaintextDatabase(File file, {int operations = 3}) {
  final db = sqlite3.open(file.path);
  try {
    db.execute(
      'CREATE TABLE local_store (key TEXT PRIMARY KEY NOT NULL, '
      'value TEXT NOT NULL, updated_at INTEGER NOT NULL)',
    );
    db.execute(
      'CREATE TABLE sync_operations (id TEXT PRIMARY KEY NOT NULL, '
      'job_id TEXT NOT NULL, operation_type TEXT NOT NULL, '
      'payload TEXT NOT NULL, state TEXT NOT NULL)',
    );
    db.execute(
      'CREATE TABLE evidence_blobs (evidence_id TEXT PRIMARY KEY NOT NULL, '
      'bytes BLOB NOT NULL)',
    );
    db.execute(
      "INSERT INTO local_store VALUES ('clean_checklist:job-1', '{}', 1)",
    );
    for (var i = 0; i < operations; i += 1) {
      db.execute('INSERT INTO sync_operations VALUES (?, ?, ?, ?, ?)', [
        'op-$i',
        'job-1',
        'assessment_clean',
        '{"n":$i}',
        'PENDING',
      ]);
    }
    db.execute('INSERT INTO evidence_blobs VALUES (?, ?)', [
      'ev-1',
      Uint8List.fromList(List<int>.generate(1024, (i) => i % 256)),
    ]);
    db.execute('PRAGMA user_version = 2');
  } finally {
    db.close();
  }
}

Map<String, int> _readCounts(File file, {String? key}) {
  final db = sqlite3.open(file.path);
  try {
    if (key != null) db.execute(offlineDatabaseKeyPragma(key));
    final tables = db
        .select(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%'",
        )
        .map((row) => row['name'] as String);
    return {
      for (final table in tables)
        table:
            db.select('SELECT COUNT(*) AS c FROM "$table"').first['c'] as int,
    };
  } finally {
    db.close();
  }
}

void main() {
  late Directory dir;
  late File mainFile;
  late String key;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('off01-migration-');
    mainFile = File(
      '${dir.path}${Platform.pathSeparator}truereport_offline.sqlite',
    );
    key = generateOfflineDatabaseKey();
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  OfflineDatabaseMigrator migrator({String? withKey}) =>
      OfflineDatabaseMigrator(mainFile: mainFile, key: withKey ?? key);

  test(
    'plaintext database is exported encrypted and every row is kept',
    () async {
      _seedPlaintextDatabase(mainFile, operations: 3);

      final result = await migrator().prepare();

      expect(result.migrated, isTrue);
      expect(result.counts['sync_operations'], 3);
      expect(result.counts['evidence_blobs'], 1);
      expect(result.counts['local_store'], 1);
      expect(
        isPlaintextSqliteFile(mainFile),
        isFalse,
        reason: 'the swapped-in database must be encrypted',
      );
      expect(_readCounts(mainFile, key: key), result.counts);

      // Payloads and blob bytes are intact, not just the row counts.
      final db = sqlite3.open(mainFile.path);
      try {
        db.execute(offlineDatabaseKeyPragma(key));
        expect(db.select('PRAGMA user_version').first.values.first, 2);
        expect(db.select('SELECT payload FROM sync_operations ORDER BY id'), [
          {'payload': '{"n":0}'},
          {'payload': '{"n":1}'},
          {'payload': '{"n":2}'},
        ]);
        final blob = db
            .select('SELECT bytes FROM evidence_blobs')
            .first['bytes'];
        expect((blob as List<int>).length, 1024);
      } finally {
        db.close();
      }

      // The plaintext original is kept as the documented backup.
      final backup = File('${mainFile.path}.bak');
      expect(backup.existsSync(), isTrue);
      expect(isPlaintextSqliteFile(backup), isTrue);
      expect(_readCounts(backup)['sync_operations'], 3);
      expect(File('${mainFile.path}.migrating').existsSync(), isFalse);
    },
  );

  test('migration is roughly fast enough (documented measurement)', () async {
    final bigDb = sqlite3.open(mainFile.path);
    try {
      bigDb.execute(
        'CREATE TABLE sync_operations (id TEXT PRIMARY KEY NOT NULL, '
        'payload TEXT NOT NULL)',
      );
      bigDb.execute('CREATE TABLE evidence_blobs (bytes BLOB NOT NULL)');
      bigDb.execute('BEGIN');
      for (var i = 0; i < 500; i += 1) {
        bigDb.execute('INSERT INTO sync_operations VALUES (?, ?)', [
          'op-$i',
          '{"index":$i}',
        ]);
      }
      bigDb.execute('INSERT INTO evidence_blobs VALUES (?)', [
        Uint8List(1024 * 256),
      ]);
      bigDb.execute('COMMIT');
    } finally {
      bigDb.close();
    }

    final result = await migrator().prepare();

    expect(result.migrated, isTrue);
    expect(result.counts['sync_operations'], 500);
    // Rough figure for the report, not a benchmark.
    // ignore: avoid_print
    print(
      'OFF-01 migration: 501 rows + 256 KiB blob -> '
      '${result.elapsed.inMilliseconds} ms (${mainFile.lengthSync()} bytes)',
    );
    expect(result.elapsed, lessThan(const Duration(seconds: 30)));
  });

  test(
    'a wrong key is surfaced and the encrypted database is untouched',
    () async {
      _seedPlaintextDatabase(mainFile);
      await migrator().prepare();
      final encryptedLength = mainFile.lengthSync();

      await expectLater(
        migrator(withKey: generateOfflineDatabaseKey()).prepare(),
        throwsA(isA<OfflineDatabaseKeyException>()),
      );

      expect(mainFile.lengthSync(), encryptedLength);
      expect(_readCounts(mainFile, key: key)['sync_operations'], 3);
    },
  );

  test('a second prepare is a no-op', () async {
    _seedPlaintextDatabase(mainFile);
    await migrator().prepare();
    final second = await migrator().prepare();
    expect(second.migrated, isFalse);
  });

  test('an interrupted export (partial staging copy) is redone', () async {
    _seedPlaintextDatabase(mainFile);
    File('${mainFile.path}.migrating').writeAsStringSync('partial');

    final result = await migrator().prepare();

    expect(result.migrated, isTrue);
    expect(result.counts['sync_operations'], 3);
    expect(File('${mainFile.path}.migrating').existsSync(), isFalse);
  });

  test(
    'an interrupted swap restores the original and migrates again',
    () async {
      _seedPlaintextDatabase(mainFile);
      await migrator().prepare();
      final backup = File('${mainFile.path}.bak');
      final staging = File('${mainFile.path}.migrating');
      // Crash between the two swap renames: original in .bak, encrypted copy
      // in .migrating, main missing.
      mainFile.renameSync(staging.path);
      expect(mainFile.existsSync(), isFalse);
      expect(backup.existsSync(), isTrue);

      final result = await migrator().prepare();

      expect(result.migrated, isTrue);
      expect(result.counts['sync_operations'], 3);
      expect(isPlaintextSqliteFile(mainFile), isFalse);
      expect(_readCounts(mainFile, key: key), result.counts);
    },
  );

  test(
    'a missing main file with only the backup is restored and migrated',
    () async {
      _seedPlaintextDatabase(mainFile);
      mainFile.renameSync('${mainFile.path}.bak');

      final result = await migrator().prepare();

      expect(result.migrated, isTrue);
      expect(result.counts['sync_operations'], 3);
      expect(isPlaintextSqliteFile(mainFile), isFalse);
    },
  );

  test('committed WAL frames are checkpointed before the export', () async {
    // Simulate a crashed process: copy main + WAL while the writer is open, so
    // the newest operations only exist in the -wal file.
    final source = File('${dir.path}${Platform.pathSeparator}source.sqlite');
    final writer = sqlite3.open(source.path);
    try {
      writer.execute('PRAGMA journal_mode = WAL');
      writer.execute('PRAGMA wal_autocheckpoint = 0');
      writer.execute(
        'CREATE TABLE sync_operations (id TEXT PRIMARY KEY NOT NULL, '
        'payload TEXT NOT NULL)',
      );
      for (var i = 0; i < 5; i += 1) {
        writer.execute('INSERT INTO sync_operations VALUES (?, ?)', [
          'op-$i',
          'p',
        ]);
      }
      source.copySync(mainFile.path);
      File('${source.path}-wal').copySync('${mainFile.path}-wal');
    } finally {
      writer.close();
    }

    final result = await migrator().prepare();

    expect(result.migrated, isTrue);
    expect(
      result.counts['sync_operations'],
      5,
      reason: 'rows committed to the WAL must not be lost',
    );
  });
}
