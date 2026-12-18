/// T-01 persistence proof: skip/N-A/unable states are ordinary assessment
/// payloads, so the offline store keeps the result code in
/// `dynamic_assessments` and the reason inside the queued `assessment_clean`
/// mutation that sync replays.
library;

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_scope.dart';
import 'package:technician_app/src/offline/offline_store.dart';

const _jobId = 'job-skip';
const _itemCode = 'BRK-1';
const _scope = OfflineScope(
  organisationId: 'org-1',
  workshopId: 'ws-1',
  userId: 'user-1',
);

Future<({String? resultCode, Map<String, dynamic> mutation})> _persist(
  OfflineStore store,
  AssessmentRequest request,
) async {
  await store.saveCleanAssessmentLocally(
    jobId: _jobId,
    itemCode: _itemCode,
    request: request,
    assessment: <String, dynamic>{
      'itemCode': _itemCode,
      'resultCode': request.resultCode,
      'reasonCode': request.reasonCode,
      'clientRevision': request.clientRevision,
      'serverRevision': 0,
      'version': request.baseVersion,
      'issueValues': const <dynamic>[],
      'measurements': const <dynamic>[],
      'evidence': const <dynamic>[],
    },
  );
  final row = await store.db
      .customSelect(
        'SELECT result_code FROM dynamic_assessments '
        'WHERE job_id = ? AND item_code = ?',
        variables: [
          Variable.withString(_jobId),
          Variable.withString(_itemCode),
        ],
      )
      .getSingle();
  final ops = await store.pendingOperations(jobId: _jobId);
  final mutation = (ops.single.payload['mutation'] as Map)
      .cast<String, dynamic>();
  return (resultCode: row.data['result_code'] as String?, mutation: mutation);
}

void main() {
  late OfflineStore store;

  setUp(() async {
    store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
    await store.bindScope(_scope);
  });

  tearDown(() async => store.close());

  test(
    'SKIPPED_TEMP persists as NOT_CHECKED in the row and op payload',
    () async {
      final saved = await _persist(
        store,
        const AssessmentRequest(
          baseVersion: 0,
          clientRevision: 7,
          resultCode: 'NOT_CHECKED',
        ),
      );
      expect(saved.resultCode, 'NOT_CHECKED');
      expect(saved.mutation['resultCode'], 'NOT_CHECKED');
    },
  );

  test('UNABLE_TO_INSPECT keeps its reason for replay', () async {
    final saved = await _persist(
      store,
      const AssessmentRequest(
        baseVersion: 0,
        clientRevision: 8,
        resultCode: 'COULD_NOT_VERIFY',
        reasonCode: 'Caliper bolt seized',
      ),
    );
    expect(saved.resultCode, 'COULD_NOT_VERIFY');
    expect(saved.mutation['resultCode'], 'COULD_NOT_VERIFY');
    expect(saved.mutation['reasonCode'], 'Caliper bolt seized');
  });
}
