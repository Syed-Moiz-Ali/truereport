import 'package:flutter/foundation.dart';

import 'offline_database_key.dart';
import 'offline_database_security.dart';

bool _warned = false;

/// Web build: SQLCipher cannot run against the drift WASM executor, so browser
/// storage stays unencrypted (OFF-01 documented residual). Secure storage is
/// deliberately not touched - no key is created where it cannot protect data.
Future<OfflineDatabaseSecurity> prepareOfflineDatabaseSecurity({
  required String databaseName,
  required OfflineKeyStore keyStore,
  required Future<String> Function() documentsDirectoryPath,
}) async {
  if (!_warned) {
    _warned = true;
    debugPrint(
      '[offline] web build: SQLCipher is not available, the offline database '
      'stays in browser storage unencrypted (OFF-01 residual)',
    );
  }
  return OfflineDatabaseSecurity(
    databasePath: '$databaseName.sqlite',
    protection: offlineDataProtectionFor(isWeb: true),
  );
}
