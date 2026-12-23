import 'dart:io';

import 'package:flutter/foundation.dart';

import 'offline_database_key.dart';
import 'offline_database_migrator.dart';
import 'offline_database_security.dart';

/// Native (mobile/desktop): SQLCipher file encryption with a key held in
/// platform secure storage.
Future<OfflineDatabaseSecurity> prepareOfflineDatabaseSecurity({
  required String databaseName,
  required OfflineKeyStore keyStore,
  required Future<String> Function() documentsDirectoryPath,
}) async {
  final directory = await documentsDirectoryPath();
  final mainFile = File(
    '$directory${Platform.pathSeparator}$databaseName.sqlite',
  );
  final databaseIsEncrypted =
      mainFile.existsSync() && !isPlaintextSqliteFile(mainFile);
  final storedKey = await keyStore.read();

  if (databaseIsEncrypted) {
    if (storedKey == null) {
      // Never write a fresh key over an encrypted database: it could only
      // make the original key unrecoverable.
      throw OfflineDatabaseKeyException(
        'the offline database is encrypted but no key is stored',
      );
    }
    if (!isValidOfflineDatabaseKey(storedKey)) {
      throw OfflineDatabaseKeyException(
        'the stored offline key is malformed and the database is encrypted',
      );
    }
  }

  final key = await ensureOfflineDatabaseKey(
    keyStore,
    replaceInvalid: !databaseIsEncrypted,
  );
  final result = await OfflineDatabaseMigrator(
    mainFile: mainFile,
    key: key,
  ).prepare();
  if (result.migrated) {
    debugPrint(
      '[offline] encrypted $databaseName in ${result.elapsed.inMilliseconds} '
      'ms (${result.counts.length} tables verified, '
      '${result.counts['sync_operations'] ?? 0} queued operations kept)',
    );
  }
  return OfflineDatabaseSecurity(
    databasePath: mainFile.path,
    protection: offlineDataProtectionFor(isWeb: false),
    key: key,
    migrated: result.migrated,
    migrationElapsed: result.elapsed,
  );
}
