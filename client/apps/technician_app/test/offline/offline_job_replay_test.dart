/// JC-05: offline job create, replay order, id mapping, held dependents,
/// rejected-retained retry and scope isolation, against a real in-memory
/// Drift store and a fake technician API.
library;

import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/features/jobs/job_create_service.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_scope.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';

import '../support/fixtures.dart' as fixtures;

const OfflineScope _scopeA = OfflineScope(
  organisationId: 'org-1',
  workshopId: 'ws-1',
  userId: 'tech-1',
);

/// Same account, different branch: a mere branch switch.
const OfflineScope _otherBranch = OfflineScope(
  organisationId: 'org-1',
  workshopId: 'ws-9',
  userId: 'tech-1',
);

/// Different account: an account change.
const OfflineScope _scopeB = OfflineScope(
  organisationId: 'org-2',
  workshopId: 'ws-2',
  userId: 'tech-2',
);

const AppFailure _network = AppFailure(
  code: 'NETWORK',
  messageKey: 'error.network',
);

Map<String, dynamic> _payload() => <String, dynamic>{
  'templateVersionId': 'tplv-self-service-1',
  'customerName': 'Ahmed Al Mansoori',
  'customerPhone': '+971502148890',
  'vehicleMake': 'Toyota',
  'vehicleModel': 'Land Cruiser',
  'consentGranted': true,
};

class _CreateCall {
  const _CreateCall(this.key, this.body);

  final String key;
  final Map<String, dynamic> body;
}

class _FakeTechnicianApi implements TechnicianApi {
  final List<_CreateCall> createCalls = <_CreateCall>[];
  final Map<String, JobSummary> jobsByKey = <String, JobSummary>{};
  final List<String> syncedJobIds = <String>[];
  final Map<String, Evidence> serverEvidence = <String, Evidence>{};

  /// Thrown by [createJob] instead of returning a job.
  Object? createError;

  /// Simulates a create whose response was lost: the server stores the job
  /// under the idempotency key, then the call fails as a transport error.
  bool loseCreateResponseOnce = false;
  int _seq = 0;

  JobSummary _newJob() {
    _seq += 1;
    return fixtures.jobSummary(
      id: 'server-job-$_seq',
      reference: 'JOB-2026-000$_seq',
      status: 'ASSIGNED',
      assignedTechnicianId: _scopeA.userId,
    );
  }

  @override
  Future<JobSummary> createJob(
    Map<String, dynamic> request, {
    String? idempotencyKey,
  }) async {
    final key = idempotencyKey ?? 'no-key';
    createCalls.add(_CreateCall(key, request));
    final error = createError;
    if (error != null) throw error;
    final existing = jobsByKey[key];
    if (loseCreateResponseOnce && existing == null) {
      jobsByKey[key] = _newJob();
      loseCreateResponseOnce = false;
      throw _network;
    }
    return jobsByKey.putIfAbsent(key, _newJob);
  }

  @override
  Future<SyncResult> sync(String jobId, SyncRequest request) async {
    syncedJobIds.add(jobId);
    return SyncResult(
      applied: request.mutations.length,
      conflicts: const <Conflict>[],
      jobVersion: 1,
    );
  }

  @override
  Future<List<Evidence>> evidenceList(String jobId, String itemCode) async =>
      const <Evidence>[];

  @override
  Future<Evidence> cleanInitEvidence(
    String jobId,
    String itemCode,
    EvidenceInitRequest request, {
    String? idempotencyKey,
  }) async {
    final row = _evidence(
      'srv-ev-${serverEvidence.length + 1}',
      jobId,
      itemCode,
      'PENDING',
      request.sha256,
    );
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
    final row = serverEvidence[evidenceId]!;
    final updated = _evidence(
      row.id,
      row.jobId,
      row.itemCode,
      'UPLOADED',
      row.sha256,
    );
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
    final row = serverEvidence[evidenceId]!;
    final updated = _evidence(
      row.id,
      row.jobId,
      row.itemCode,
      'VERIFIED',
      row.sha256,
    );
    serverEvidence[evidenceId] = updated;
    return updated;
  }

  Evidence _evidence(
    String id,
    String jobId,
    String itemCode,
    String status,
    String? sha,
  ) => Evidence(
    id: id,
    jobId: jobId,
    itemCode: itemCode,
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

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<LocalJob> _createOffline(
  JobCreateService service,
  _FakeTechnicianApi api,
) async {
  api.createError = _network;
  final outcome = await service.createJob(_payload());
  api.createError = null;
  expect(outcome.isQueued, isTrue);
  return outcome.localJob!;
}

Future<void> _seedAssessment(OfflineStore store, String jobId) {
  return store.saveCleanAssessmentLocally(
    jobId: jobId,
    itemCode: 'ac_cooling',
    request: const AssessmentRequest(
      baseVersion: 0,
      clientRevision: 1,
      resultCode: 'PASS',
      score: 90,
    ),
    assessment: <String, dynamic>{
      'itemCode': 'ac_cooling',
      'resultCode': 'PASS',
      'evidence': const <dynamic>[],
    },
  );
}

Future<void> _seedEvidence(OfflineStore store, String jobId) {
  return store.queueEvidence(
    jobId: jobId,
    itemId: 'brake_pads_front',
    bytes: Uint8List.fromList(<int>[1, 2, 3]),
    mimeType: 'image/jpeg',
    sha256: 'sha-evidence',
    clean: true,
  );
}

Future<Map<String, Object?>> _row(
  OfflineStore store,
  String sql, {
  required List<String> columns,
}) async {
  final row = await store.db.customSelect(sql).getSingle();
  return <String, Object?>{
    for (final column in columns) column: row.data[column],
  };
}

void main() {
  late OfflineStore store;
  late _FakeTechnicianApi api;
  late JobCreateService service;
  late SyncService sync;

  setUp(() async {
    store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
    api = _FakeTechnicianApi();
    service = JobCreateService(api, store);
    sync = SyncService(api, store);
    await store.bindScope(_scopeA);
  });

  tearDown(() async => store.close());

  test(
    'offline create saves a scoped local job and its job_create op',
    () async {
      final local = await _createOffline(service, api);

      final saved = await store.localJob(local.localId);
      expect(saved, isNotNull);
      expect(saved!.state, LocalJobState.local);
      expect(saved.payload, _payload());
      expect(saved.serverJobId, isNull);
      expect(saved.reference, local.localId);

      final ops = await store.pendingOperations();
      expect(ops, hasLength(1));
      expect(ops.single.type, 'job_create');
      expect(ops.single.id, 'job-create-${local.localId}');
      expect(ops.single.jobId, local.localId);
      expect(ops.single.state, 'PENDING');
      expect(ops.single.payload['localId'], local.localId);
      expect(ops.single.payload['job'], _payload());

      // Both rows carry the signed-in scope, never a payload-supplied one.
      for (final table in <String>['offline_jobs', 'sync_operations']) {
        final scoped = await _row(
          store,
          'SELECT organisation_id, workshop_id, user_id FROM $table',
          columns: <String>['organisation_id', 'workshop_id', 'user_id'],
        );
        expect(scoped['organisation_id'], _scopeA.organisationId);
        expect(scoped['workshop_id'], _scopeA.workshopId);
        expect(scoped['user_id'], _scopeA.userId);
      }
    },
  );

  test('online create hits the API only: no local job, no op', () async {
    final outcome = await service.createJob(_payload());

    expect(outcome.isQueued, isFalse);
    expect(outcome.job, isNotNull);
    expect(api.createCalls, hasLength(1));
    expect(api.createCalls.single.body, _payload());
    expect(api.createCalls.single.key, isNotEmpty);
    expect(await store.localJobs(), isEmpty);
    expect(await store.pendingOperations(), isEmpty);
  });

  test('online rejection is rethrown and nothing is queued', () async {
    api.createError = const AppFailure(
      code: 'JOB_CREATE_DISABLED',
      messageKey: 'error.jobs.createDisabled',
      statusCode: 403,
    );

    await expectLater(
      service.createJob(_payload()),
      throwsA(isA<AppFailure>()),
    );
    expect(await store.localJobs(), isEmpty);
    expect(await store.pendingOperations(), isEmpty);
  });

  test(
    'reconnect drains the create first and remaps dependents to the server id',
    () async {
      final local = await _createOffline(service, api);
      await _seedAssessment(store, local.localId);

      final report = await sync.syncAll();

      expect(report.synced, 2);
      expect(report.failed, 0);
      expect(report.rejected, 0);
      // The replay key is the stable op id (same one the online attempt used).
      expect(api.createCalls.last.key, 'job-create-${local.localId}');
      // The dependent drained against the mapped server id.
      expect(api.syncedJobIds, <String>['server-job-1']);

      final saved = await store.localJob(local.localId);
      expect(saved!.state, LocalJobState.synced);
      expect(saved.serverJobId, 'server-job-1');
      expect(saved.serverReference, 'JOB-2026-0001');
      expect(saved.reference, 'JOB-2026-0001');
      expect(await store.pendingOperations(), isEmpty);

      // Local dependent rows follow the mapping too.
      final assessment = await _row(
        store,
        'SELECT job_id FROM dynamic_assessments',
        columns: <String>['job_id'],
      );
      expect(assessment['job_id'], 'server-job-1');
    },
  );

  test('dependents are held (never sent) until the create succeeds', () async {
    final local = await _createOffline(service, api);
    await _seedAssessment(store, local.localId);
    await _seedEvidence(store, local.localId);
    api.createError = const AppFailure(
      code: 'SERVER_ERROR',
      messageKey: 'error.generic',
      statusCode: 500,
    );

    final first = await sync.syncAll();

    expect(first.failed, 1);
    expect(first.held, 2);
    expect(api.syncedJobIds, isEmpty);
    expect(api.serverEvidence, isEmpty);
    final held = await store.pendingOperations();
    expect(
      held.firstWhere((op) => op.type == 'assessment_clean').state,
      'PENDING',
    );
    expect(
      held.firstWhere((op) => op.type == 'evidence_clean').state,
      'PENDING',
    );

    api.createError = null;
    final second = await sync.syncAll();

    expect(second.held, 0);
    expect(second.failed, 0);
    expect(second.synced, 3);
    expect(api.syncedJobIds, <String>['server-job-1']);
    expect(api.serverEvidence.values.single.status, 'VERIFIED');
    expect(await store.pendingOperations(), isEmpty);
  });

  test('suspended-org replay is rejected-but-retained and syncs after reactivation', () async {
    final local = await _createOffline(service, api);
    await _seedAssessment(store, local.localId);
    api.createError = const AppFailure(
      code: 'SUBSCRIPTION_SUSPENDED',
      messageKey: 'error.subscription.suspended',
      statusCode: 403,
    );

    final report = await sync.syncAll();

    expect(report.rejected, 1);
    expect(report.held, 1);
    final retained = await store.localJob(local.localId);
    expect(retained!.state, LocalJobState.rejected);
    expect(retained.rejectReason, 'SUBSCRIPTION_SUSPENDED');
    // Nothing is deleted: the payload and the dependent are still here.
    expect(retained.payload, _payload());
    final ops = await store.pendingOperations();
    expect(ops.firstWhere((op) => op.type == 'job_create').state, 'REJECTED');
    expect(
      ops.firstWhere((op) => op.type == 'assessment_clean').state,
      'PENDING',
    );

    // Rejected creates are never retried automatically.
    final callsBefore = api.createCalls.length;
    await sync.syncAll();
    expect(api.createCalls, hasLength(callsBefore));

    // Reactivated: the retry path (UI is JC-06) re-queues, the replay runs.
    api.createError = null;
    expect(await sync.retryRejected(), 1);
    final after = await sync.syncAll();

    expect(after.rejected, 0);
    expect(after.synced, 2);
    expect((await store.localJob(local.localId))!.state, LocalJobState.synced);
    expect(await store.pendingOperations(), isEmpty);
  });

  test(
    'lost create response: replay with the same key adopts, no duplicate',
    () async {
      api.loseCreateResponseOnce = true;

      final outcome = await service.createJob(_payload());

      expect(outcome.isQueued, isTrue);
      expect(api.jobsByKey, hasLength(1), reason: 'server created it already');
      final key = api.jobsByKey.keys.single;

      await sync.syncAll();

      expect(api.jobsByKey, hasLength(1), reason: 'replay must not duplicate');
      expect(api.createCalls.map((call) => call.key).toSet(), <String>{key});
      final saved = await store.localJob(outcome.localJob!.localId);
      expect(saved!.state, LocalJobState.synced);
      expect(saved.serverJobId, api.jobsByKey[key]!.id);
    },
  );

  test(
    'cross-branch: local jobs replay only under their stored scope',
    () async {
      final local = await _createOffline(service, api);

      await store.bindScope(_otherBranch);
      expect(await store.localJobs(), isEmpty);
      final other = await sync.syncAll();
      expect(other.synced, 0);
      expect(api.createCalls, hasLength(1), reason: 'only the failed attempt');

      await store.bindScope(_scopeA);
      expect(await store.localJobs(), hasLength(1));
      await sync.syncAll();
      expect(
        (await store.localJob(local.localId))!.state,
        LocalJobState.synced,
      );
    },
  );

  test(
    'sign-out keeps local job creates for recovery, bound to their scope',
    () async {
      final local = await _createOffline(service, api);

      await store.clearAccountData();

      expect(await store.localJob(local.localId), isNotNull);
      expect(await store.pendingOperations(), hasLength(1));

      // An account change on the same device wipes account data but keeps the
      // unsynced queue of the previous account, invisible to the new one.
      await store.bindScope(_scopeB);
      expect(await store.localJobs(), isEmpty);
      expect(await store.pendingOperations(), isEmpty);
      final kept = await _row(
        store,
        'SELECT local_id, organisation_id, workshop_id, user_id FROM offline_jobs',
        columns: <String>[
          'local_id',
          'organisation_id',
          'workshop_id',
          'user_id',
        ],
      );
      expect(kept['local_id'], local.localId);
      expect(kept['organisation_id'], _scopeA.organisationId);
      expect(kept['workshop_id'], _scopeA.workshopId);
      expect(kept['user_id'], _scopeA.userId);
    },
  );

  test('rejected queue counts as pending work, not as synced', () async {
    await _createOffline(service, api);
    api.createError = const AppFailure(
      code: 'JOB_VALIDATION_FAILED',
      messageKey: 'error.validation.failed',
      statusCode: 422,
    );
    await sync.syncAll();

    final status = await store.syncQueueStatus();
    expect(status.rejected, 1);
    expect(status.total, 1);
    expect(await store.pendingCount(), 1);
  });
}
