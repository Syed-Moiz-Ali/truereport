import 'offline_database_key.dart';
import 'offline_database_security_stub.dart'
    if (dart.library.io) 'offline_database_security_io.dart'
    as platform;

/// How the offline database is protected on the running platform.
enum OfflineDataProtection {
  /// SQLCipher-encrypted database file, key in platform secure storage.
  sqlcipher,

  /// Web build: browser storage without SQLCipher - documented residual
  /// (OFF-01), never reported as encrypted.
  webResidual,
}

/// Pure platform rule (unit-testable without a browser): only native builds
/// get SQLCipher; the web build keeps its browser storage.
OfflineDataProtection offlineDataProtectionFor({required bool isWeb}) =>
    isWeb ? OfflineDataProtection.webResidual : OfflineDataProtection.sqlcipher;

/// Where the offline database opens and with which key.
class OfflineDatabaseSecurity {
  const OfflineDatabaseSecurity({
    required this.databasePath,
    required this.protection,
    this.key,
    this.migrated = false,
    this.migrationElapsed,
  });

  /// Absolute path of the database file (unused on web).
  final String databasePath;

  final OfflineDataProtection protection;

  /// SQLCipher raw key (64 hex chars); null on the web residual. Never log it.
  final String? key;

  /// True when a plaintext database was converted during this call.
  final bool migrated;

  /// Rough wall-clock time of the prepare step when a migration ran.
  final Duration? migrationElapsed;
}

/// Resolves the key and makes sure the database file is ready for opening.
///
/// Native: reads/creates the secure-storage key, migrates a plaintext database
/// to SQLCipher and verifies it. Web: logs the documented residual and does
/// not touch secure storage. Implemented per platform by conditional import.
Future<OfflineDatabaseSecurity> prepareOfflineDatabaseSecurity({
  required String databaseName,
  required OfflineKeyStore keyStore,
  required Future<String> Function() documentsDirectoryPath,
}) => platform.prepareOfflineDatabaseSecurity(
  databaseName: databaseName,
  keyStore: keyStore,
  documentsDirectoryPath: documentsDirectoryPath,
);
