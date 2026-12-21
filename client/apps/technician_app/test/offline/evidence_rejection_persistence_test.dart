/// TCH-03/REC-11: a permanent evidence refusal is persisted with the evidence
/// row, so the REJECTED state and its reason survive an app restart, while a
/// network failure stays retryable and is never mistaken for a rejection.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';

const String _jobId = 'job-1';
const String _itemCode = 'item-1';

CapturedEvidence _captured() => CapturedEvidence(
  type: 'PHOTO',
  bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
  mime: 'image/jpeg',
  capturedAt: '2026-12-22T09:00:00Z',
  captureSource: 'CAMERA',
  width: 1280,
  height: 720,
);

ApiFailure _rejection() => const ApiFailure(
  code: 'EVIDENCE_INVALID',
  messageKey: 'error.evidence.invalid',
  statusCode: 422,
  errors: <Map<String, dynamic>>[
    <String, dynamic>{
      'field': 'mime',
      'code': 'UNSUPPORTED',
      'messageEn': 'Unsupported photo type',
      'messageAr': 'نوع الصورة غير مدعوم',
    },
  ],
);

/// Direct upload path: the init call refuses the capture for good.
class _RejectingUploadApi implements TechnicianApi {
  @override
  Future<Evidence> cleanInitEvidence(
    String jobId,
    String itemCode,
    EvidenceInitRequest request, {
    String? idempotencyKey,
  }) async => throw _rejection();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

/// Sync path: the queued evidence is listed, then refused on init.
class _RejectingSyncApi implements TechnicianApi {
  @override
  Future<List<Evidence>> evidenceList(String jobId, String itemCode) async =>
      const <Evidence>[];

  @override
  Future<Evidence> cleanInitEvidence(
    String jobId,
    String itemCode,
    EvidenceInitRequest request, {
    String? idempotencyKey,
  }) async => throw _rejection();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

/// Sync path: the device is offline (no HTTP response at all).
class _OfflineSyncApi implements TechnicianApi {
  @override
  Future<List<Evidence>> evidenceList(String jobId, String itemCode) async =>
      const <Evidence>[];

  @override
  Future<Evidence> cleanInitEvidence(
    String jobId,
    String itemCode,
    EvidenceInitRequest request, {
    String? idempotencyKey,
  }) async =>
      throw const AppFailure(code: 'NETWORK', messageKey: 'error.network');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<LocalEvidence> _seedQueuedEvidence(OfflineStore store) =>
    store.queueEvidence(
      jobId: _jobId,
      itemId: _itemCode,
      bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
      mimeType: 'image/jpeg',
      sha256: 'sha-evidence',
      type: 'PHOTO',
      deviceId: 'dev-1',
      width: 1280,
      height: 720,
      capturedAt: '2026-12-22T09:00:00Z',
      clean: true,
    );

void main() {
  group('direct upload rejection', () {
    test('is persisted with the row and survives close/reopen', () async {
      final dir = await Directory.systemTemp.createTemp('rec11-evidence-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/offline.sqlite');

      var store = OfflineStore(
        OfflineDatabase(NativeDatabase(file)),
        strictScope: false,
      );
      final queue = EvidenceUploadQueue(
        api: _RejectingUploadApi(),
        store: store,
        jobId: _jobId,
        itemCode: _itemCode,
        deviceId: () async => 'dev-1',
        wait: (_) async {},
      );
      final result = await queue.enqueue(_captured());
      queue.dispose();

      expect(result.outcome, EvidenceUploadOutcome.failed);
      final live = (await store.evidenceForItem(_jobId, _itemCode)).single;
      expect(live.state, 'REJECTED');
      final reason = EvidenceRejection.tryParse(live.rejectReason);
      expect(reason, isNotNull);
      expect(reason!.code, 'EVIDENCE_INVALID');
      expect(reason.statusCode, 422);
      expect(reason.errors.single['messageEn'], 'Unsupported photo type');
      await store.close();

      // Restart: a fresh store over the same database file.
      store = OfflineStore(
        OfflineDatabase(NativeDatabase(file)),
        strictScope: false,
      );
      addTearDown(store.close);
      final reopened = (await store.evidenceForItem(_jobId, _itemCode)).single;
      expect(reopened.state, 'REJECTED');
      expect(
        EvidenceRejection.tryParse(reopened.rejectReason)?.statusCode,
        422,
        reason: 'the reason must survive the restart, not just the badge',
      );
    });
  });

  group('sync outcome', () {
    late OfflineStore store;

    setUp(() {
      store = OfflineStore(
        OfflineDatabase(NativeDatabase.memory()),
        strictScope: false,
      );
    });

    tearDown(() async => store.close());

    test('a 4xx retires the operation and marks the row rejected', () async {
      await _seedQueuedEvidence(store);

      final report = await SyncService(_RejectingSyncApi(), store).syncAll();

      expect(report.rejected, 1);
      expect(report.failed, 0);
      final row = (await store.evidenceForItem(_jobId, _itemCode)).single;
      expect(row.state, 'REJECTED');
      expect(
        EvidenceRejection.tryParse(row.rejectReason)?.code,
        'EVIDENCE_INVALID',
      );
      final op = (await store.pendingOperations(jobId: _jobId)).single;
      expect(op.state, 'REJECTED');
      expect(op.nextAttemptAt, isNull, reason: 'never retried automatically');
    });

    test('a network failure stays failed and retryable', () async {
      await _seedQueuedEvidence(store);

      final report = await SyncService(_OfflineSyncApi(), store).syncAll();

      expect(report.failed, 1);
      expect(report.rejected, 0);
      final row = (await store.evidenceForItem(_jobId, _itemCode)).single;
      expect(row.state, 'PENDING');
      expect(row.rejectReason, isNull);
      final op = (await store.pendingOperations(jobId: _jobId)).single;
      expect(op.state, 'FAILED');
      expect(op.nextAttemptAt, isNotNull, reason: 'backoff is scheduled');
    });
  });
}
