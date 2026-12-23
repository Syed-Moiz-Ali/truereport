import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_database_key.dart';
import 'package:technician_app/src/offline/offline_database_migrator.dart';
import 'package:technician_app/src/offline/offline_database_security.dart';
import 'package:technician_app/src/offline/offline_store.dart';

class _MemoryKeyStore implements OfflineKeyStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}

void main() {
  test('platform rule: native encrypts, web stays the documented residual', () {
    expect(
      offlineDataProtectionFor(isWeb: true),
      OfflineDataProtection.webResidual,
      reason:
          'drift WASM has no SQLCipher; the web build must never claim '
          'encryption (OFF-01 residual)',
    );
    expect(
      offlineDataProtectionFor(isWeb: false),
      OfflineDataProtection.sqlcipher,
    );
  });

  test('the production path encrypts the store and keeps the queue on '
      'sign-out', () async {
    final dir = await Directory.systemTemp.createTemp('off01-store-');
    addTearDown(() async {
      if (dir.existsSync()) await dir.delete(recursive: true);
    });
    // drift_flutter asks path_provider for the sqlite temp directory; the
    // documents directory is injected below.
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final keyStore = _MemoryKeyStore();
    OfflineDatabase open() => OfflineDatabase.production(
      keyStore: keyStore,
      documentsDirectoryPath: () async => dir.path,
    );

    var store = OfflineStore(open(), strictScope: false);
    await store.queueEvidence(
      jobId: 'job-1',
      itemId: 'item-a',
      bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
      mimeType: 'image/jpeg',
      sha256: 'sha-evidence',
      clean: true,
    );
    expect(await store.pendingCount(), 1);

    // Sign-out wipe (M1-11): account data goes, the unsynced queue stays.
    await store.clearAccountData();
    expect(
      await store.pendingCount(),
      1,
      reason: 'the queue is kept for management-controlled recovery',
    );
    await store.close();

    final file = File(
      '${dir.path}${Platform.pathSeparator}truereport_offline.sqlite',
    );
    expect(file.existsSync(), isTrue);
    expect(
      isPlaintextSqliteFile(file),
      isFalse,
      reason: 'the database on disk must be SQLCipher-encrypted',
    );
    expect(isValidOfflineDatabaseKey(keyStore.value!), isTrue);

    // Restart: same secure-storage key opens the same encrypted queue.
    store = OfflineStore(open(), strictScope: false);
    addTearDown(store.close);
    expect(await store.pendingCount(), 1);
    final evidence = await store.evidenceForItem('job-1', 'item-a');
    expect(evidence.single.bytes, <int>[1, 2, 3, 4]);
  });
}
