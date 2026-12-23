import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure-storage slot of the offline database encryption key.
///
/// The value is a 64-character lower-case hex string (32 random bytes). It is
/// written once, read at every open and never logged, printed or copied into
/// the database itself.
const String offlineDatabaseKeyName = 'truereport.offline_key';

/// Key length in bytes (SQLCipher raw-key form: 256 bits).
const int offlineDatabaseKeyBytes = 32;

/// The narrow secure-storage seam the offline database needs.
///
/// Tests implement it in memory; production uses [SecureOfflineKeyStore] over
/// `flutter_secure_storage` (the same pattern as the session store in
/// `packages/auth`).
abstract interface class OfflineKeyStore {
  Future<String?> read();

  Future<void> write(String value);

  Future<void> delete();
}

/// Platform secure storage (Keystore / Keychain / DPAPI / libsecret).
class SecureOfflineKeyStore implements OfflineKeyStore {
  SecureOfflineKeyStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: offlineDatabaseKeyName);

  @override
  Future<void> write(String value) =>
      _storage.write(key: offlineDatabaseKeyName, value: value);

  @override
  Future<void> delete() => _storage.delete(key: offlineDatabaseKeyName);
}

/// Raised when the stored key cannot open the offline database.
///
/// The device data is left untouched: a wrong or missing key is surfaced,
/// never "recovered" by deleting the database. Messages never contain key
/// material.
class OfflineDatabaseKeyException implements Exception {
  OfflineDatabaseKeyException(this.message);

  final String message;

  @override
  String toString() => 'OfflineDatabaseKeyException: $message';
}

final RegExp _keyPattern = RegExp(r'^[0-9a-f]{64}$');

/// Whether [value] is the exact raw-key form SQLCipher expects.
bool isValidOfflineDatabaseKey(String value) => _keyPattern.hasMatch(value);

/// The SQLCipher raw-key literal (`"x'<hex>'"`) used after `KEY`.
///
/// [key] must be a validated hex key ([isValidOfflineDatabaseKey]); hex cannot
/// break out of the SQL string.
String offlineDatabaseKeyLiteral(String key) => '"x\'$key\'"';

/// The `PRAGMA key` statement issued before any read on an encrypted database.
String offlineDatabaseKeyPragma(String key) =>
    'PRAGMA key = ${offlineDatabaseKeyLiteral(key)}';

/// 32 bytes from the platform CSPRNG, lower-case hex.
String generateOfflineDatabaseKey() {
  final random = Random.secure();
  final bytes = List<int>.generate(
    offlineDatabaseKeyBytes,
    (_) => random.nextInt(256),
  );
  return bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
}

/// Reads the stored key or creates and persists it exactly once.
///
/// [replaceInvalid] must only be true when no encrypted database exists yet:
/// replacing a key that an encrypted database was written with would make
/// that database unreadable. Callers detecting an encrypted database pass
/// false and surface the malformed-key case instead.
Future<String> ensureOfflineDatabaseKey(
  OfflineKeyStore store, {
  bool replaceInvalid = false,
}) async {
  final existing = await store.read();
  if (existing != null && isValidOfflineDatabaseKey(existing)) {
    return existing;
  }
  if (existing != null && !replaceInvalid) {
    throw OfflineDatabaseKeyException(
      'the stored offline key is malformed and the database is encrypted',
    );
  }
  final key = generateOfflineDatabaseKey();
  await store.write(key);
  return key;
}
