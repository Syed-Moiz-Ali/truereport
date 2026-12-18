/// T-04: conflict preservation.
///
/// Both payloads survive repeated 409 reports, re-saving an item never
/// resets an unresolved conflict operation, a sync retry never deletes an
/// open conflict, and resolutions are recorded with an audit trail.
library;

import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';

import '../support/fixtures.dart' as fixtures;

const String _jobId = 'job-t04';
const String _itemCode = 'brake_pads_front';
const String _opId = 'assessment-clean-$_jobId-$_itemCode';

class _NoCallApi implements TechnicianApi {
  int syncCalls = 0;

  @override
  Future<SyncResult> sync(String jobId, SyncRequest request) async {
    syncCalls += 1;
    return const SyncResult(applied: 0, conflicts: [], jobVersion: 1);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<void> _seedAnswer(
  OfflineStore store, {
  int clientRevision = 100,
  String resultCode = 'PASS',
}) => store.saveCleanAssessmentLocally(
  jobId: _jobId,
  itemCode: _itemCode,
  request: AssessmentRequest(
    baseVersion: 0,
    clientRevision: clientRevision,
    resultCode: resultCode,
    score: 90,
  ),
  assessment: <String, dynamic>{
    'itemCode': _itemCode,
    'resultCode': resultCode,
    'score': 90,
  },
);

Conflict _conflict({
  required String? serverPayload,
  required String? clientPayload,
  int serverRevision = 2,
  int clientRevision = 100,
}) => Conflict(
  itemCode: _itemCode,
  clientRevision: clientRevision,
  serverRevision: serverRevision,
  serverPayloadJson: serverPayload,
  clientPayloadJson: clientPayload,
);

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
    'a later 409 without a server payload never overwrites the record',
    () async {
      await _seedAnswer(store);
      await store.recordSyncConflict(
        jobId: _jobId,
        conflict: _conflict(
          serverPayload: jsonEncode(<String, dynamic>{'resultCode': 'PASS'}),
          clientPayload: jsonEncode(<String, dynamic>{'resultCode': 'DEFECT'}),
        ),
      );
      // Same conflict id (same item + client revision), reported again by a
      // thrown 409 that carries no payloads, with a newer server revision.
      await store.recordSyncConflict(
        jobId: _jobId,
        conflict: _conflict(
          serverPayload: null,
          clientPayload: null,
          serverRevision: 5,
        ),
      );

      final open = await store.openConflicts(jobId: _jobId);
      expect(open, hasLength(1));
      expect(open.single.serverRevision, 5);
      expect(jsonDecode(open.single.serverPayloadJson!), <String, dynamic>{
        'resultCode': 'PASS',
      });
      expect(jsonDecode(open.single.clientPayloadJson!), <String, dynamic>{
        'resultCode': 'DEFECT',
      });
    },
  );

  test(
    're-saving an item keeps the CONFLICT operation and its attempts',
    () async {
      await store.saveCleanChecklist(fixtures.checklist(completed: 0));
      await _seedAnswer(store);
      await store.recordSyncConflict(
        jobId: _jobId,
        conflict: _conflict(
          serverPayload: jsonEncode(<String, dynamic>{'resultCode': 'PASS'}),
          clientPayload: jsonEncode(<String, dynamic>{'resultCode': 'DEFECT'}),
        ),
      );
      await store.markCleanAssessmentConflict(
        jobId: _jobId,
        itemCode: _itemCode,
      );
      await store.setOperationState(
        _opId,
        'CONFLICT',
        error: 'SYNC_CONFLICT',
        attempts: 2,
      );

      // The technician edits the same item again.
      await _seedAnswer(store, clientRevision: 200, resultCode: 'ATTENTION');

      final op = (await store.pendingOperations()).single;
      expect(op.state, 'CONFLICT');
      expect(op.attempts, 2);
      expect(op.lastError, 'SYNC_CONFLICT');
      // The payload still follows the latest local edit...
      final mutation = op.payload['mutation'] as Map<String, dynamic>;
      expect(mutation['resultCode'], 'ATTENTION');
      // ...while the preserved conflict record is untouched.
      final open = await store.openConflicts(jobId: _jobId);
      expect(open, hasLength(1));
      expect(jsonDecode(open.single.clientPayloadJson!), <String, dynamic>{
        'resultCode': 'DEFECT',
      });
    },
  );

  test('a sync retry never deletes an unresolved conflict', () async {
    final api = _NoCallApi();
    await _seedAnswer(store);
    await store.recordSyncConflict(
      jobId: _jobId,
      conflict: _conflict(serverPayload: null, clientPayload: '{}'),
    );
    await store.setOperationState(_opId, 'CONFLICT', attempts: 1);

    final report = await SyncService(api, store).syncAll();

    expect(api.syncCalls, 0, reason: 'a conflict is resolved, never replayed');
    expect(report.conflicts, 1);
    expect((await store.pendingOperations()).single.state, 'CONFLICT');
    expect(await store.openConflicts(jobId: _jobId), hasLength(1));
  });

  test('resolution options are recorded with an audit trail', () async {
    Future<Map<String, dynamic>> row(String id) async {
      final result = await store.db
          .customSelect(
            'SELECT state, resolution, resolved_at, server_payload_json, '
            'client_payload_json FROM sync_conflicts WHERE id = ?',
            variables: [Variable.withString(id)],
          )
          .getSingle();
      return result.data;
    }

    await _seedAnswer(store);
    await store.recordSyncConflict(
      jobId: _jobId,
      conflict: _conflict(
        serverPayload: jsonEncode(<String, dynamic>{'resultCode': 'PASS'}),
        clientPayload: jsonEncode(<String, dynamic>{'resultCode': 'DEFECT'}),
      ),
    );
    final firstId = (await store.openConflicts()).single.id;

    await store.resolveConflictUseServer(firstId);
    final data = await row(firstId);
    expect(data['state'], 'RESOLVED');
    expect(data['resolution'], 'USE_SERVER');
    expect(data['resolved_at'], isNotNull);
    // The payloads stay on the resolved record (audit, never deleted).
    expect(data['server_payload_json'], isNotNull);
    expect(data['client_payload_json'], isNotNull);
    expect(await store.openConflicts(), isEmpty);

    // A fresh conflict on the same item resolves the other way.
    await _seedAnswer(store, clientRevision: 300, resultCode: 'DEFECT');
    await store.recordSyncConflict(
      jobId: _jobId,
      conflict: _conflict(
        serverPayload: jsonEncode(<String, dynamic>{'resultCode': 'PASS'}),
        clientPayload: jsonEncode(<String, dynamic>{'resultCode': 'DEFECT'}),
        clientRevision: 300,
      ),
    );
    final secondId = (await store.openConflicts()).single.id;
    expect(secondId, isNot(firstId));
    await store.resolveConflictKeepMine(secondId);

    expect((await row(secondId))['resolution'], 'KEEP_LOCAL');
    expect((await row(firstId))['resolution'], 'USE_SERVER');
  });
}
