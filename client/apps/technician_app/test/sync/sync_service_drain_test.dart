/// FIX.3 / D-C2 + D-FF-11 drain tests for the real `SyncService` against a
/// real in-memory `OfflineStore` and a fake server API that mirrors the
/// server evidence lifecycle (init dedupe by sha, octet-stream content,
/// complete).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';

import '../support/fixtures.dart' as fixtures;

const String _jobId = 'job-1001';
const String _item1 = 'brake_pads_front';
const String _item2 = 'ac_cooling';
final String _sha = List<String>.filled(32, 'ab').join();

enum _SyncMode { apply, conflict }

class _UploadCall {
  _UploadCall(this.evidenceId, this.contentType, this.byteCount);

  final String evidenceId;
  final String contentType;
  final int byteCount;
}

class _FakeTechnicianApi implements TechnicianApi {
  _SyncMode syncMode = _SyncMode.apply;
  int completeFailuresRemaining = 0;

  final List<String> log = <String>[];
  final List<String> appliedItemCodes = <String>[];
  final List<_UploadCall> uploadCalls = <_UploadCall>[];
  final Map<String, Evidence> serverEvidence = <String, Evidence>{};
  int initCalls = 0;
  int _seq = 0;

  Evidence _row(String id, String sha, String status) => Evidence(
    id: id,
    jobId: _jobId,
    itemCode: _item1,
    type: 'PHOTO',
    status: status,
    mime: 'image/jpeg',
    bytes: 3,
    sha256: sha,
    capturedAt: '2026-03-12T06:20:00Z',
    captureSource: 'CAMERA',
    deviceId: 'dev-1',
    width: 1200,
    height: 900,
    durationMs: null,
    captionEn: null,
    captionAr: null,
    posterAvailable: false,
    qualityStatus: null,
    contentUrl: null,
    createdAt: '2026-03-12T06:20:00Z',
  );

  Evidence _withStatus(Evidence row, String status) => Evidence(
    id: row.id,
    jobId: row.jobId,
    itemCode: row.itemCode,
    type: row.type,
    status: status,
    mime: row.mime,
    bytes: row.bytes,
    sha256: row.sha256,
    capturedAt: row.capturedAt,
    captureSource: row.captureSource,
    deviceId: row.deviceId,
    width: row.width,
    height: row.height,
    durationMs: row.durationMs,
    captionEn: row.captionEn,
    captionAr: row.captionAr,
    posterAvailable: row.posterAvailable,
    qualityStatus: row.qualityStatus,
    contentUrl: row.contentUrl,
    createdAt: row.createdAt,
  );

  @override
  Future<SyncResult> sync(String jobId, SyncRequest request) async {
    log.add('sync');
    if (syncMode == _SyncMode.conflict) {
      final mutation = request.mutations.single;
      final serverMap = <String, dynamic>{
        ...fixtures
            .assessment(
              itemCode: mutation.itemCode,
              resultCode: 'DEFECT_FOUND',
              severityCode: 'MAJOR',
              score: 40,
            )
            .toJson(),
        'id': 'assess-srv',
        'version': 2,
        'serverRevision': 2,
      };
      return SyncResult(
        applied: 0,
        conflicts: <Conflict>[
          Conflict(
            itemCode: mutation.itemCode,
            clientRevision: mutation.clientRevision,
            serverRevision: 2,
            serverPayloadJson: jsonEncode(serverMap),
            clientPayloadJson: jsonEncode(mutation.toJson()),
          ),
        ],
        jobVersion: 7,
      );
    }
    appliedItemCodes.addAll(request.mutations.map((m) => m.itemCode));
    return SyncResult(
      applied: request.mutations.length,
      conflicts: const <Conflict>[],
      jobVersion: 7,
    );
  }

  @override
  Future<List<Evidence>> evidenceList(String jobId, String itemCode) async {
    log.add('list');
    return serverEvidence.values
        .where((row) => row.jobId == jobId && row.itemCode == itemCode)
        .toList(growable: false);
  }

  @override
  Future<Evidence> cleanInitEvidence(
    String jobId,
    String itemCode,
    EvidenceInitRequest request, {
    String? idempotencyKey,
  }) async {
    log.add('init');
    initCalls++;
    for (final row in serverEvidence.values) {
      if (row.itemCode == itemCode && row.sha256 == request.sha256) {
        return row;
      }
    }
    _seq++;
    final row = _row('srv-ev-$_seq', request.sha256, 'PENDING');
    serverEvidence[row.id] = row;
    return row;
  }

  @override
  Future<Evidence> uploadEvidenceContent(
    String jobId,
    String itemCode,
    String evidenceId,
    List<int> bytes, {
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  }) async {
    log.add('put');
    uploadCalls.add(_UploadCall(evidenceId, contentType, bytes.length));
    final row = serverEvidence[evidenceId]!;
    final updated = _withStatus(row, 'UPLOADED');
    serverEvidence[evidenceId] = updated;
    return updated;
  }

  @override
  Future<Evidence> cleanCompleteEvidence(
    String jobId,
    String itemCode,
    String evidenceId,
    EvidenceCompleteRequest request,
  ) async {
    log.add('complete');
    if (completeFailuresRemaining > 0) {
      completeFailuresRemaining--;
      throw const AppFailure(
        code: 'SERVER_ERROR',
        messageKey: 'error.generic',
        statusCode: 500,
      );
    }
    final row = serverEvidence[evidenceId]!;
    final updated = _withStatus(row, 'VERIFIED');
    serverEvidence[evidenceId] = updated;
    return updated;
  }

  @override
  Future<void> deleteEvidence(
    String jobId,
    String itemCode,
    String evidenceId,
  ) async {
    serverEvidence.remove(evidenceId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<void> _seedEvidence(OfflineStore store) {
  return store.queueEvidence(
    jobId: _jobId,
    itemId: _item1,
    bytes: Uint8List.fromList(<int>[1, 2, 3]),
    mimeType: 'image/jpeg',
    sha256: _sha,
    type: 'PHOTO',
    deviceId: 'dev-1',
    width: 1200,
    height: 900,
    capturedAt: '2026-03-12T06:20:00Z',
    clean: true,
  );
}

Future<void> _seedAnswer(
  OfflineStore store,
  String itemCode,
  int clientRevision,
) {
  return store.saveCleanAssessmentLocally(
    jobId: _jobId,
    itemCode: itemCode,
    request: AssessmentRequest(
      baseVersion: 0,
      clientRevision: clientRevision,
      resultCode: 'PASS',
      score: 90,
    ),
    assessment: fixtures
        .assessment(itemCode: itemCode, resultCode: 'PASS', score: 90)
        .toJson(),
  );
}

void main() {
  late OfflineStore store;

  setUp(() {
    store = OfflineStore(
      OfflineDatabase(NativeDatabase.memory()),
      strictScope: false,
    );
  });

  tearDown(() async => store.close());

  test(
    'clean drain: assessments first, evidence uploads once, nothing left',
    () async {
      final api = _FakeTechnicianApi();
      final service = SyncService(api, store);
      await store.saveCleanChecklist(fixtures.checklist(completed: 0));
      // Evidence queued *before* the answers on purpose: the drain must still
      // save assessments first so evidence attaches to a saved assessment.
      await _seedEvidence(store);
      await _seedAnswer(store, _item1, 100);
      await _seedAnswer(store, _item2, 101);

      final report = await service.syncAll();

      expect(report.synced, 3);
      expect(report.failed, 0);
      expect(report.conflicts, 0);
      expect(api.appliedItemCodes, containsAll(<String>[_item1, _item2]));
      expect(api.appliedItemCodes.length, 2);
      expect(api.serverEvidence.length, 1);
      expect(api.serverEvidence.values.single.status, 'VERIFIED');
      expect(api.uploadCalls.length, 1);
      // The 415 root cause: drain must send the contract content type.
      expect(api.uploadCalls.single.contentType, 'application/octet-stream');
      expect(
        api.log.indexOf('init'),
        greaterThan(api.log.lastIndexOf('sync')),
        reason: 'evidence init must happen after assessment sync',
      );
      expect(await store.pendingOperations(jobId: _jobId), isEmpty);
      expect(await store.openConflicts(jobId: _jobId), isEmpty);
    },
  );

  test('forced conflict: record kept with both payloads, evidence waits, use-server drains', () async {
    final api = _FakeTechnicianApi()..syncMode = _SyncMode.conflict;
    final service = SyncService(api, store);
    await store.saveCleanChecklist(fixtures.checklist(completed: 0));
    await _seedAnswer(store, _item1, 100);
    await _seedEvidence(store);

    final report = await service.syncAll();

    expect(report.conflicts, 1);
    expect(report.synced, 0);
    // Evidence was never attempted against the conflicted assessment.
    expect(api.initCalls, 0);
    expect(api.serverEvidence, isEmpty);

    final ops = await store.pendingOperations(jobId: _jobId);
    final assessmentOp = ops.singleWhere((op) => op.type == 'assessment_clean');
    final evidenceOp = ops.singleWhere((op) => op.type == 'evidence_clean');
    expect(assessmentOp.state, 'CONFLICT');
    expect(evidenceOp.state, 'PENDING');

    final open = await store.openConflicts(jobId: _jobId);
    expect(open.length, 1);
    final serverPayload =
        jsonDecode(open.single.serverPayloadJson!) as Map<String, dynamic>;
    final clientPayload =
        jsonDecode(open.single.clientPayloadJson!) as Map<String, dynamic>;
    expect(serverPayload['resultCode'], 'DEFECT_FOUND');
    expect(clientPayload['resultCode'], 'PASS');

    await store.resolveConflictUseServer(open.single.id);
    final report2 = await service.syncAll();

    expect(report2.failed, 0);
    expect(api.serverEvidence.length, 1);
    expect(api.serverEvidence.values.single.status, 'VERIFIED');
    expect(api.uploadCalls.single.contentType, 'application/octet-stream');
    expect(await store.pendingOperations(jobId: _jobId), isEmpty);
    expect(await store.openConflicts(jobId: _jobId), isEmpty);
  });

  test(
    'interrupt after upload: retry resumes without duplicating evidence',
    () async {
      final api = _FakeTechnicianApi()..completeFailuresRemaining = 1;
      final service = SyncService(api, store);
      await store.saveCleanChecklist(fixtures.checklist(completed: 0));
      await _seedAnswer(store, _item1, 100);
      await _seedEvidence(store);

      final first = await service.syncAll();
      expect(first.synced, 1);
      expect(first.failed, 1);
      expect(api.serverEvidence.length, 1);
      expect(api.serverEvidence.values.single.status, 'UPLOADED');
      expect(api.uploadCalls.length, 1);

      final second = await service.syncAll();
      expect(second.failed, 0);
      expect(
        api.serverEvidence.length,
        1,
        reason: 'retry must not duplicate evidence',
      );
      expect(api.serverEvidence.values.single.status, 'VERIFIED');
      expect(
        api.uploadCalls.length,
        1,
        reason: 'content already uploaded must not re-PUT',
      );
      expect(
        api.initCalls,
        1,
        reason: 'retry must reuse the existing server row',
      );
      expect(await store.pendingOperations(jobId: _jobId), isEmpty);
    },
  );
}
