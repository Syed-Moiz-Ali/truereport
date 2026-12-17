/// Engine tests for the T6 additive conflict resolutions
/// (`OfflineStore.resolveConflictUseServer` / `resolveConflictKeepMine`)
/// against a real in-memory offline database.
library;

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';

import '../support/fixtures.dart' as fixtures;

const String _jobId = 'job-1001';
const String _itemCode = 'brake_pads_front';

class _Seed {
  _Seed(this.conflictId);

  final String conflictId;
}

/// Seeds: cached checklist -> local save queued -> server conflict
/// recorded -> local assessment marked CONFLICT (the sync-service
/// post-conflict state). Returns the open conflict's id.
Future<_Seed> _seedConflict(
  OfflineStore store, {
  String? serverPayloadJson,
  String? clientPayloadJson,
  int serverRevision = 3,
}) async {
  await store.saveCleanChecklist(fixtures.checklist(completed: 0));
  final localAssessment = fixtures
      .assessment(
        itemCode: _itemCode,
        resultCode: 'DEFECT_FOUND',
        severityCode: 'MAJOR',
        score: 40,
      )
      .toJson();
  const localRequest = AssessmentRequest(
    baseVersion: 0,
    clientRevision: 100,
    resultCode: 'DEFECT_FOUND',
    score: 40,
    severityCode: 'MAJOR',
    notesEn: 'Worn pads',
  );
  await store.saveCleanAssessmentLocally(
    jobId: _jobId,
    itemCode: _itemCode,
    request: localRequest,
    assessment: localAssessment,
  );
  await store.recordSyncConflict(
    jobId: _jobId,
    conflict: Conflict(
      itemCode: _itemCode,
      clientRevision: 100,
      serverRevision: serverRevision,
      serverPayloadJson: serverPayloadJson,
      clientPayloadJson: clientPayloadJson ?? jsonEncode(localRequest.toJson()),
    ),
  );
  await store.markCleanAssessmentConflict(jobId: _jobId, itemCode: _itemCode);
  final open = await store.openConflicts(jobId: _jobId);
  return _Seed(open.single.id);
}

Map<String, dynamic> _serverAssessmentMap() => <String, dynamic>{
  ...fixtures
      .assessment(itemCode: _itemCode, resultCode: 'PASS', score: 95)
      .toJson(),
  'id': 'assess-srv',
  'version': 3,
  'serverRevision': 3,
};

Future<Assessment?> _cachedAssessment(OfflineStore store) async {
  final checklist = await store.loadCleanChecklist(_jobId);
  return checklist?.item(_itemCode)?.assessment;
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

  test('use-server writes the server payload and resolves', () async {
    final seed = await _seedConflict(
      store,
      serverPayloadJson: jsonEncode(_serverAssessmentMap()),
    );
    // Precondition: local value is hidden behind the conflict state.
    expect(await _cachedAssessment(store), isNull);

    await store.resolveConflictUseServer(seed.conflictId);

    expect(await store.openConflicts(jobId: _jobId), isEmpty);
    final adopted = await _cachedAssessment(store);
    expect(adopted, isNotNull);
    expect(adopted!.resultCode, 'PASS');
    expect(adopted.score, 95);

    final ops = await store.pendingOperations(jobId: _jobId);
    expect(
      ops.any((op) => op.id == 'assessment-clean-$_jobId-$_itemCode'),
      isFalse,
      reason: 'the queued local operation must be dropped',
    );
  });

  test('use-server is idempotent on retry', () async {
    final seed = await _seedConflict(
      store,
      serverPayloadJson: jsonEncode(_serverAssessmentMap()),
    );

    await store.resolveConflictUseServer(seed.conflictId);
    await store.resolveConflictUseServer(seed.conflictId);

    expect((await _cachedAssessment(store))?.resultCode, 'PASS');
    expect(await store.openConflicts(jobId: _jobId), isEmpty);
  });

  test('use-server with no server assessment clears the local value', () async {
    final seed = await _seedConflict(store, serverPayloadJson: null);

    await store.resolveConflictUseServer(seed.conflictId);

    expect(await _cachedAssessment(store), isNull);
    expect(await store.openConflicts(jobId: _jobId), isEmpty);
    final ops = await store.pendingOperations(jobId: _jobId);
    expect(
      ops.any((op) => op.id == 'assessment-clean-$_jobId-$_itemCode'),
      isFalse,
    );
  });

  test('keep-mine re-queues with the server version as base', () async {
    final seed = await _seedConflict(
      store,
      serverPayloadJson: jsonEncode(_serverAssessmentMap()),
    );

    await store.resolveConflictKeepMine(seed.conflictId);

    expect(await store.openConflicts(jobId: _jobId), isEmpty);

    // The local value is visible again, as a queued change.
    final restored = await _cachedAssessment(store);
    expect(restored, isNotNull);
    expect(restored!.resultCode, 'DEFECT_FOUND');
    expect(restored.score, 40);

    final ops = await store.pendingOperations(jobId: _jobId);
    final op = ops.singleWhere(
      (op) => op.id == 'assessment-clean-$_jobId-$_itemCode',
    );
    expect(op.state, 'PENDING');
    expect(op.payload['baseVersion'], 3);
    final mutation = op.payload['mutation'] as Map<String, dynamic>;
    expect(mutation['baseVersion'], 3);
    expect(mutation['resultCode'], 'DEFECT_FOUND');
    expect(mutation['idempotencyKey'], 'resolve-keep-${seed.conflictId}');
  });

  test('keep-mine falls back to serverRevision-1 without payload', () async {
    final seed = await _seedConflict(
      store,
      serverPayloadJson: null,
      serverRevision: 7,
    );

    await store.resolveConflictKeepMine(seed.conflictId);

    final ops = await store.pendingOperations(jobId: _jobId);
    final op = ops.singleWhere(
      (op) => op.id == 'assessment-clean-$_jobId-$_itemCode',
    );
    // Insert sets version=0/server_revision=1; updates increment
    // both, so version == serverRevision - 1 without a payload.
    expect(op.payload['baseVersion'], 6);
  });

  test('keep-mine is idempotent on retry', () async {
    final seed = await _seedConflict(
      store,
      serverPayloadJson: jsonEncode(_serverAssessmentMap()),
    );

    await store.resolveConflictKeepMine(seed.conflictId);
    await store.resolveConflictKeepMine(seed.conflictId);

    final ops = await store.pendingOperations(jobId: _jobId);
    final matching = ops
        .where((op) => op.id == 'assessment-clean-$_jobId-$_itemCode')
        .toList();
    expect(matching, hasLength(1));
    expect(matching.single.payload['baseVersion'], 3);
    expect((await _cachedAssessment(store))?.resultCode, 'DEFECT_FOUND');
  });

  test('keep-mine without a local payload throws and stays open', () async {
    final seed = await _seedConflict(
      store,
      serverPayloadJson: jsonEncode(_serverAssessmentMap()),
      clientPayloadJson: '',
    );

    await expectLater(
      store.resolveConflictKeepMine(seed.conflictId),
      throwsA(isA<StateError>()),
    );
    expect(await store.openConflicts(jobId: _jobId), hasLength(1));
  });
}
