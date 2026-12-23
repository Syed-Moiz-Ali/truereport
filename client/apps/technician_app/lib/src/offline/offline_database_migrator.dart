import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'offline_database_key.dart';

/// The 16-byte header every unencrypted SQLite database starts with.
const List<int> sqlitePlaintextHeader = <int>[
  0x53, 0x51, 0x4c, 0x69, 0x74, 0x65, 0x20, 0x66, //
  0x6f, 0x72, 0x6d, 0x61, 0x74, 0x20, 0x33, 0x00,
];

/// Whether [file] is a plaintext SQLite database (SQLCipher encrypts the
/// header, so an encrypted file never starts with it).
///
/// A missing file is not plaintext; an empty file is treated as plaintext
/// because there is nothing to lose and it will be recreated encrypted.
bool isPlaintextSqliteFile(File file) {
  if (!file.existsSync()) return false;
  if (file.lengthSync() == 0) return true;
  final handle = file.openSync();
  try {
    final header = handle.readSync(sqlitePlaintextHeader.length);
    if (header.length < sqlitePlaintextHeader.length) return true;
    for (var i = 0; i < sqlitePlaintextHeader.length; i += 1) {
      if (header[i] != sqlitePlaintextHeader[i]) return false;
    }
    return true;
  } finally {
    handle.closeSync();
  }
}

/// Raised when a migration step cannot complete safely.
class OfflineDatabaseMigrationException implements Exception {
  OfflineDatabaseMigrationException(this.message);

  final String message;

  @override
  String toString() => 'OfflineDatabaseMigrationException: $message';
}

/// What [OfflineDatabaseMigrator.prepare] did.
class OfflineDatabaseMigrationResult {
  const OfflineDatabaseMigrationResult({
    required this.migrated,
    required this.elapsed,
    required this.counts,
  });

  /// True when a plaintext database was exported into an encrypted one.
  final bool migrated;

  /// Wall-clock time of the whole prepare step (rough, for the report).
  final Duration elapsed;

  /// Per-table row counts verified on the encrypted copy (empty when nothing
  /// was migrated).
  final Map<String, int> counts;
}

/// Converts the technician offline SQLite file to a SQLCipher-encrypted one.
///
/// The plaintext original is never deleted: it is renamed to `<db>.bak` after
/// the encrypted copy has been verified (row counts per table, including the
/// unsynced queue, `PRAGMA user_version` and `PRAGMA integrity_check`). A
/// documented cleanup step removes the backup once the encrypted database is
/// accepted on device.
///
/// Crash-safe by construction: the encrypted copy is built in `<db>.migrating`
/// and the swap is two renames. An interrupted run is recovered on the next
/// open - the complete plaintext original is restored from the backup and the
/// migration is simply redone, so a partial copy is never trusted.
class OfflineDatabaseMigrator {
  OfflineDatabaseMigrator({required this.mainFile, required this.key});

  final File mainFile;
  final String key;

  File get _stagingFile => File('${mainFile.path}.migrating');

  File get _backupFile => File('${mainFile.path}.bak');

  Future<OfflineDatabaseMigrationResult> prepare() async {
    final stopwatch = Stopwatch()..start();
    _recoverInterruptedRun();
    if (!mainFile.existsSync()) {
      return OfflineDatabaseMigrationResult(
        migrated: false,
        elapsed: stopwatch.elapsed,
        counts: const <String, int>{},
      );
    }
    if (!isPlaintextSqliteFile(mainFile)) {
      _counts(mainFile, key: key);
      _deleteIfExists(_stagingFile);
      return OfflineDatabaseMigrationResult(
        migrated: false,
        elapsed: stopwatch.elapsed,
        counts: const <String, int>{},
      );
    }

    // Plaintext database: export a complete copy, verify it, then swap.
    _deleteIfExists(_stagingFile);
    final sourceCounts = _counts(mainFile);
    final sourceVersion = _userVersion(mainFile);
    _exportIntoStaging();
    final migratedCounts = _verifyStaging(sourceCounts, sourceVersion);
    _swapKeepingPlaintextBackup();
    return OfflineDatabaseMigrationResult(
      migrated: true,
      elapsed: stopwatch.elapsed,
      counts: migratedCounts,
    );
  }

  /// Finishes or rolls back a previous run that was interrupted mid-swap.
  void _recoverInterruptedRun() {
    if (mainFile.existsSync()) return;
    if (_backupFile.existsSync()) {
      // The plaintext original is complete: restore it and redo the export
      // instead of trusting a staging copy.
      _backupFile.renameSync(mainFile.path);
      _deleteIfExists(_stagingFile);
      return;
    }
    if (_stagingFile.existsSync()) {
      // No original left: only a fully readable encrypted copy is promoted.
      // An unreadable one is kept and surfaced (never silently discarded).
      _counts(_stagingFile, key: key, integrityCheck: true);
      _stagingFile.renameSync(mainFile.path);
    }
  }

  void _exportIntoStaging() {
    final db = sqlite3.open(mainFile.path);
    try {
      _checkpointWriteAheadLog(db);
      db.execute(
        'ATTACH DATABASE ${_sqlString(_stagingFile.path)} ' // gate-allow: literal - SQL statement, not user copy.
        'AS encrypted KEY ${offlineDatabaseKeyLiteral(key)}',
      );
      db.select("SELECT sqlcipher_export('encrypted')");
      final userVersion = db.select('PRAGMA user_version').first.values.first;
      db.execute('PRAGMA encrypted.user_version = $userVersion');
      db.execute(
        'DETACH DATABASE encrypted', // gate-allow: literal - SQL statement, not user copy.
      );
    } on SqliteException catch (error) {
      throw OfflineDatabaseMigrationException(
        'cannot export the offline database: ${error.message}',
      );
    } finally {
      db.close();
    }
  }

  /// Flushes committed WAL frames into the main file before it is copied, so
  /// unsynced operations written just before a crash are not lost.
  void _checkpointWriteAheadLog(Database db) {
    final mode = db.select('PRAGMA journal_mode').first.values.first;
    if ('$mode'.toLowerCase() == 'wal') {
      db.select('PRAGMA wal_checkpoint(TRUNCATE)');
    }
  }

  Map<String, int> _verifyStaging(
    Map<String, int> sourceCounts,
    int sourceVersion,
  ) {
    try {
      if (isPlaintextSqliteFile(_stagingFile)) {
        throw OfflineDatabaseMigrationException(
          'the migrated copy is not encrypted',
        );
      }
      final targetCounts = _counts(
        _stagingFile,
        key: key,
        integrityCheck: true,
      );
      for (final entry in sourceCounts.entries) {
        if (targetCounts[entry.key] != entry.value) {
          throw OfflineDatabaseMigrationException(
            'row count mismatch after migration for ${entry.key}: '
            '${entry.value} -> ${targetCounts[entry.key]}',
          );
        }
      }
      if (_userVersion(_stagingFile, key: key) != sourceVersion) {
        throw OfflineDatabaseMigrationException(
          'schema version lost in migration',
        );
      }
      return targetCounts;
    } catch (_) {
      _deleteIfExists(_stagingFile);
      rethrow;
    }
  }

  void _swapKeepingPlaintextBackup() {
    // The old plaintext database is kept, never deleted: a previous backup is
    // rotated to a timestamped name first so no plaintext copy is ever lost.
    if (_backupFile.existsSync()) {
      _backupFile.renameSync(
        '${_backupFile.path}.${DateTime.now().millisecondsSinceEpoch}',
      );
    }
    _deleteSidecars(mainFile);
    mainFile.renameSync(_backupFile.path);
    _stagingFile.renameSync(mainFile.path);
  }

  void _deleteSidecars(File database) {
    for (final suffix in const <String>['-wal', '-shm']) {
      _deleteIfExists(File('${database.path}$suffix'));
    }
  }

  Map<String, int> _counts(
    File file, {
    String? key,
    bool integrityCheck = false,
  }) {
    final db = sqlite3.open(file.path);
    try {
      if (key != null) {
        db.execute(offlineDatabaseKeyPragma(key));
      }
      if (integrityCheck) {
        final integrity = db
            .select('PRAGMA integrity_check')
            .first
            .values
            .first;
        if (integrity != 'ok') {
          throw OfflineDatabaseMigrationException(
            'integrity check failed: $integrity',
          );
        }
      }
      final tables = db
          .select(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name NOT LIKE 'sqlite_%' ORDER BY name",
          )
          .map((row) => row['name'] as String)
          .toList(growable: false);
      return <String, int>{
        for (final table in tables)
          table:
              db
                      .select(
                        'SELECT COUNT(*) AS c FROM '
                        '${_sqlIdentifier(table)}',
                      )
                      .first['c']
                  as int,
      };
    } on SqliteException catch (error) {
      if (key != null) {
        throw OfflineDatabaseKeyException(
          'cannot read the offline database with the stored key '
          '(${error.message}); the data is kept, not reset',
        );
      }
      throw OfflineDatabaseMigrationException(
        'cannot read the offline database: ${error.message}',
      );
    } finally {
      db.close();
    }
  }

  int _userVersion(File file, {String? key}) {
    final db = sqlite3.open(file.path);
    try {
      if (key != null) {
        db.execute(offlineDatabaseKeyPragma(key));
      }
      return db.select('PRAGMA user_version').first.values.first as int;
    } on SqliteException catch (error) {
      if (key != null) {
        throw OfflineDatabaseKeyException(
          'cannot read the offline database with the stored key '
          '(${error.message}); the data is kept, not reset',
        );
      }
      throw OfflineDatabaseMigrationException(
        'cannot read the offline database: ${error.message}',
      );
    } finally {
      db.close();
    }
  }

  static String _sqlString(String value) => "'${value.replaceAll("'", "''")}'";

  static String _sqlIdentifier(String value) =>
      '"${value.replaceAll('"', '""')}"';

  static void _deleteIfExists(File file) {
    if (file.existsSync()) file.deleteSync();
  }
}
