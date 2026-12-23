import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/offline/offline_database_key.dart';

class _MemoryKeyStore implements OfflineKeyStore {
  String? value;
  int writes = 0;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
    writes += 1;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}

void main() {
  group('generation', () {
    test('is 32 bytes of lower-case hex in the SQLCipher raw-key form', () {
      final key = generateOfflineDatabaseKey();
      expect(key, hasLength(offlineDatabaseKeyBytes * 2));
      expect(isValidOfflineDatabaseKey(key), isTrue);
      expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('uses the CSPRNG, so two keys differ', () {
      expect(generateOfflineDatabaseKey(), isNot(generateOfflineDatabaseKey()));
    });

    test('rejects anything but the exact raw-key form', () {
      expect(isValidOfflineDatabaseKey(''), isFalse);
      expect(isValidOfflineDatabaseKey('abc'), isFalse);
      expect(isValidOfflineDatabaseKey('A' * 64), isFalse);
      expect(isValidOfflineDatabaseKey('g' * 64), isFalse);
      expect(isValidOfflineDatabaseKey('a' * 65), isFalse);
    });

    test('the pragma/literal never leaves the quoted raw-key form', () {
      final key = 'ab' * 32;
      expect(offlineDatabaseKeyLiteral(key), '"x\'${'ab' * 32}\'"');
      expect(offlineDatabaseKeyPragma(key), 'PRAGMA key = "x\'${'ab' * 32}\'"');
    });
  });

  group('secure-storage roundtrip (in-memory store)', () {
    test('creates and persists the key exactly once', () async {
      final store = _MemoryKeyStore();
      final first = await ensureOfflineDatabaseKey(store);
      expect(isValidOfflineDatabaseKey(first), isTrue);
      expect(store.value, first);
      expect(store.writes, 1);

      final second = await ensureOfflineDatabaseKey(store);
      expect(second, first, reason: 'an existing key is never regenerated');
      expect(store.writes, 1);
    });

    test('keeps a valid stored key', () async {
      final store = _MemoryKeyStore()..value = generateOfflineDatabaseKey();
      final before = store.value;
      expect(await ensureOfflineDatabaseKey(store), before);
      expect(store.writes, 0);
    });

    test('a malformed stored key is surfaced, never replaced', () async {
      final store = _MemoryKeyStore()..value = 'not-a-key';
      await expectLater(
        ensureOfflineDatabaseKey(store),
        throwsA(isA<OfflineDatabaseKeyException>()),
      );
      expect(store.value, 'not-a-key');
      expect(store.writes, 0);
    });

    test('a malformed stored key may be replaced only without an encrypted '
        'database', () async {
      final store = _MemoryKeyStore()..value = 'not-a-key';
      final key = await ensureOfflineDatabaseKey(store, replaceInvalid: true);
      expect(isValidOfflineDatabaseKey(key), isTrue);
      expect(store.value, key);
      expect(store.writes, 1);
    });
  });
}
