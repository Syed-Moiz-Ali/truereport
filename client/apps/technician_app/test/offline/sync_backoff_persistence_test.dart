/// T-04: the retry backoff is persisted per operation and survives a
/// restart; it grows exponentially, is capped, and honours 429 Retry-After.
library;

import 'dart:io';

import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_backoff.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';

const String _jobId = 'job-t04';
const String _itemCode = 'brake_pads_front';

class _FailingApi implements TechnicianApi {
  AppFailure error = const AppFailure(
    code: 'SERVER_ERROR',
    messageKey: 'error.generic',
    statusCode: 500,
  );
  int syncCalls = 0;

  @override
  Future<SyncResult> sync(String jobId, SyncRequest request) async {
    syncCalls += 1;
    throw error;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<void> _seedAnswer(OfflineStore store) =>
    store.saveCleanAssessmentLocally(
      jobId: _jobId,
      itemCode: _itemCode,
      request: const AssessmentRequest(
        baseVersion: 0,
        clientRevision: 100,
        resultCode: 'PASS',
        score: 90,
      ),
      assessment: const <String, dynamic>{
        'itemCode': _itemCode,
        'resultCode': 'PASS',
        'score': 90,
      },
    );

void main() {
  late Directory tempDir;
  late File dbFile;
  late List<OfflineStore> opened;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('t04-backoff');
    dbFile = File('${tempDir.path}/offline.sqlite');
    opened = <OfflineStore>[];
  });

  tearDown(() async {
    for (final store in opened) {
      await store.close();
    }
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  OfflineStore openStore() {
    final store = OfflineStore(
      OfflineDatabase(NativeDatabase(dbFile)),
      strictScope: false,
    );
    opened.add(store);
    return store;
  }

  Future<void> closeStore(OfflineStore store) async {
    opened.remove(store);
    await store.close();
  }

  test('backoff persists across restart and grows per attempt', () async {
    final api = _FailingApi();
    var clock = DateTime.utc(2026, 12, 18, 9);
    SyncService serviceFor(OfflineStore store) => SyncService(
      api,
      store,
      backoff: SyncBackoffPolicy(jitter: () => 0),
      now: () => clock,
    );

    final first = openStore();
    await _seedAnswer(first);
    final firstRun = await serviceFor(first).syncAll();
    expect(firstRun.failed, 1);
    var op = (await first.pendingOperations()).single;
    expect(op.state, 'FAILED');
    expect(op.attempts, 1);
    final firstDeadline = op.nextAttemptAt!;
    expect(
      firstDeadline.millisecondsSinceEpoch - clock.millisecondsSinceEpoch,
      const Duration(seconds: 5).inMilliseconds,
    );

    // Automatic drains respect the deadline while it is in the future.
    clock = clock.add(const Duration(seconds: 1));
    await serviceFor(first).syncAll(respectBackoff: true);
    expect(api.syncCalls, 1);

    // Restart: close the database and reopen it from the same file.
    await closeStore(first);
    final second = openStore();
    op = (await second.pendingOperations()).single;
    expect(
      op.nextAttemptAt!.millisecondsSinceEpoch,
      firstDeadline.millisecondsSinceEpoch,
    );
    expect(op.attempts, 1);

    // Due: the next attempt runs and the delay doubles (5s -> 10s).
    clock = firstDeadline;
    await serviceFor(second).syncAll(respectBackoff: true);
    expect(api.syncCalls, 2);
    op = (await second.pendingOperations()).single;
    expect(op.attempts, 2);
    expect(
      op.nextAttemptAt!.millisecondsSinceEpoch - clock.millisecondsSinceEpoch,
      const Duration(seconds: 10).inMilliseconds,
    );

    // A manual drain retries immediately regardless of the deadline.
    clock = clock.add(const Duration(seconds: 1));
    await serviceFor(second).syncAll();
    expect(api.syncCalls, 3);
  });

  test('backoff is capped after repeated failures', () async {
    final api = _FailingApi();
    var clock = DateTime.utc(2026, 12, 18, 9);
    final store = openStore();
    final service = SyncService(
      api,
      store,
      backoff: SyncBackoffPolicy(jitter: () => 0),
      now: () => clock,
    );
    await _seedAnswer(store);

    var lastDelay = Duration.zero;
    for (var attempt = 0; attempt < 10; attempt += 1) {
      await service.syncAll();
      final op = (await store.pendingOperations()).single;
      lastDelay = op.nextAttemptAt!.difference(clock);
      clock = op.nextAttemptAt!;
    }
    expect(lastDelay, const Duration(minutes: 5));
    final op = (await store.pendingOperations()).single;
    expect(op.attempts, 10);
  });

  test('429 Retry-After is honoured exactly', () async {
    final api = _FailingApi()
      ..error = const AppFailure(
        code: 'RATE_LIMITED',
        messageKey: 'error.rateLimited',
        statusCode: 429,
        retryAfter: Duration(seconds: 90),
      );
    final clock = DateTime.utc(2026, 12, 18, 9);
    final store = openStore();
    final service = SyncService(
      api,
      store,
      backoff: SyncBackoffPolicy(jitter: () => 0),
      now: () => clock,
    );
    await _seedAnswer(store);

    await service.syncAll();

    final op = (await store.pendingOperations()).single;
    expect(op.state, 'FAILED');
    expect(
      op.nextAttemptAt!.millisecondsSinceEpoch - clock.millisecondsSinceEpoch,
      const Duration(seconds: 90).inMilliseconds,
    );
  });
}
