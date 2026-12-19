/// M1-11: tenant scoping, sign-out wipe and queue retention for the
/// technician offline store.
library;

import 'dart:typed_data';

import 'package:domain/domain.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_scope.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const OfflineScope _scopeA = OfflineScope(
  organisationId: 'org-1',
  workshopId: 'ws-1',
  userId: 'tech-1',
);
const OfflineScope _scopeB = OfflineScope(
  organisationId: 'org-2',
  workshopId: 'ws-2',
  userId: 'tech-2',
);

/// Same account, different branch: a mere branch switch (never wipes).
const OfflineScope _otherBranch = OfflineScope(
  organisationId: 'org-1',
  workshopId: 'ws-9',
  userId: 'tech-1',
);

const String _jobId = 'job-1001';

class _RecordingApi implements TechnicianApi {
  final List<String> syncedItems = <String>[];

  @override
  Future<SyncResult> sync(String jobId, SyncRequest request) async {
    syncedItems.add(request.mutations.single.itemCode);
    return const SyncResult(applied: 1, conflicts: [], jobVersion: 1);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<int> _count(OfflineDatabase db, String table) async {
  final row = await db
      .customSelect('SELECT COUNT(*) AS c FROM $table')
      .getSingle();
  return row.data['c'] as int;
}

Future<void> _seedEvidence(OfflineStore store, {String jobId = _jobId}) {
  return store.queueEvidence(
    jobId: jobId,
    itemId: 'brake_pads_front',
    bytes: Uint8List.fromList(<int>[1, 2, 3]),
    mimeType: 'image/jpeg',
    sha256: 'sha-evidence',
    clean: true,
  );
}

Future<void> _seedAssessment(OfflineStore store, String itemCode) {
  return store.saveCleanAssessmentLocally(
    jobId: _jobId,
    itemCode: itemCode,
    request: const AssessmentRequest(
      baseVersion: 0,
      clientRevision: 1,
      resultCode: 'PASS',
      score: 90,
    ),
    assessment: <String, dynamic>{
      'itemCode': itemCode,
      'resultCode': 'PASS',
      'evidence': const <dynamic>[],
    },
  );
}

void main() {
  late OfflineStore store;

  setUp(() {
    store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
  });

  tearDown(() async => store.close());

  group('scoped queries', () {
    test('another branch never sees the first branch queue or cache', () async {
      await store.bindScope(_scopeA);
      await _seedEvidence(store);
      await store.saveCleanChecklist(fixtures.checklist());

      await store.bindScope(_otherBranch);
      expect(await store.pendingOperations(), isEmpty);
      expect((await store.syncQueueStatus()).total, 0);
      expect(await store.pendingCount(), 0);
      expect(await store.evidenceForItem(_jobId, 'brake_pads_front'), isEmpty);
      expect(await store.loadCleanChecklist(_jobId), isNull);

      // Back under the original assignment the work is intact (branch
      // switches rebind, they never wipe).
      await store.bindScope(_scopeA);
      expect(await store.pendingOperations(), hasLength(1));
      expect(await store.loadCleanChecklist(_jobId), isNotNull);
    });

    test('scopes conflicts too', () async {
      await store.bindScope(_scopeA);
      await store.recordSyncConflict(
        jobId: _jobId,
        conflict: const Conflict(
          itemCode: 'item-a',
          clientRevision: 1,
          serverRevision: 2,
          serverPayloadJson: '{"resultCode":"PASS"}',
          clientPayloadJson: '{"resultCode":"FAIL"}',
        ),
      );
      expect(await store.openConflicts(), hasLength(1));
      await store.bindScope(_scopeB);
      expect(await store.openConflicts(), isEmpty);
    });

    test(
      'strict store without a scope reads nothing and rejects writes',
      () async {
        expect(await store.pendingOperations(), isEmpty);
        expect(await store.openConflicts(), isEmpty);
        expect(await store.loadCleanChecklist(_jobId), isNull);
        expect((await store.syncQueueStatus()).total, 0);
        await expectLater(
          store.saveCleanChecklist(fixtures.checklist()),
          throwsStateError,
        );
        await expectLater(_seedEvidence(store), throwsStateError);
      },
    );
  });

  group('binding and wipe', () {
    test('first sign-in adopts unattributed legacy rows', () async {
      // Pre-v2 rows have no scope columns (written before the migration).
      final legacy = OfflineStore(store.db, strictScope: false);
      await _seedEvidence(legacy);
      expect(await store.pendingOperations(), isEmpty);

      await store.bindScope(_scopeA);

      expect(await store.pendingOperations(), hasLength(1));
      expect(
        await store.evidenceForItem(_jobId, 'brake_pads_front'),
        hasLength(1),
      );
    });

    test('branch switch only rebinds: account data is not wiped', () async {
      await store.bindScope(_scopeA);
      await store.saveCleanChecklist(fixtures.checklist());
      final localBefore = await _count(store.db, 'local_store');

      await store.bindScope(_otherBranch);

      expect(await _count(store.db, 'local_store'), localBefore);
      // Hidden under the new branch, not deleted.
      expect(await store.loadCleanChecklist(_jobId), isNull);
      await store.bindScope(_scopeA);
      expect(await store.loadCleanChecklist(_jobId), isNotNull);
    });

    test('account change wipes account data and keeps the queue', () async {
      await store.bindScope(_scopeA);
      await store.saveCleanChecklist(fixtures.checklist());
      await _seedEvidence(store);
      await _seedAssessment(store, 'item-a');
      await store.recordSyncConflict(
        jobId: _jobId,
        conflict: const Conflict(
          itemCode: 'item-a',
          clientRevision: 1,
          serverRevision: 2,
          serverPayloadJson: null,
          clientPayloadJson: '{"resultCode":"PASS"}',
        ),
      );

      await store.bindScope(_scopeB);

      expect(await _count(store.db, 'local_store'), 0);
      expect(await _count(store.db, 'sync_operations'), 2);
      expect(await _count(store.db, 'evidence_blobs'), 1);
      expect(await _count(store.db, 'dynamic_assessments'), 1);
      expect(await _count(store.db, 'sync_conflicts'), 1);
    });

    test('sign-out wipe clears account data, keeps unsynced work', () async {
      await store.bindScope(_scopeA);
      await store.saveCleanChecklist(fixtures.checklist());
      await _seedEvidence(store);
      await _seedAssessment(store, 'item-a');
      // The server already has this assessment: its row is cache.
      await store.markCleanAssessmentReceived(
        jobId: _jobId,
        itemCode: 'item-a',
        assessment: <String, dynamic>{'itemCode': 'item-a'},
      );
      await _seedAssessment(store, 'item-b');
      await store.recordSyncConflict(
        jobId: _jobId,
        conflict: const Conflict(
          itemCode: 'item-b',
          clientRevision: 1,
          serverRevision: 2,
          serverPayloadJson: null,
          clientPayloadJson: '{"resultCode":"PASS"}',
        ),
      );

      await store.clearAccountData();

      // Wiped: cached jobs/checklists/drafts.
      expect(await _count(store.db, 'local_store'), 0);
      // Kept: the queue, the evidence it still needs, unresolved work.
      expect(await _count(store.db, 'sync_operations'), 2);
      expect(await _count(store.db, 'evidence_blobs'), 1);
      expect(await store.pendingOperations(), hasLength(2));
      expect(await store.openConflicts(), hasLength(1));
      final assessments = await store.db
          .customSelect('SELECT item_code FROM dynamic_assessments')
          .get();
      expect(assessments.map((row) => row.data['item_code']), <String>[
        'item-b',
      ], reason: 'RECEIVED cache rows are wiped, unresolved rows kept');
    });

    test('orphaned evidence (no queue row) is wiped', () async {
      await store.bindScope(_scopeA);
      await _seedEvidence(store);
      final evidence = (await store.evidenceForItem(
        _jobId,
        'brake_pads_front',
      )).single;
      await store.removeOperation('evidence-${evidence.id}');

      await store.clearAccountData();

      expect(await _count(store.db, 'evidence_blobs'), 0);
    });

    test('resolved conflicts are wiped, open ones kept', () async {
      await store.bindScope(_scopeA);
      await store.recordSyncConflict(
        jobId: _jobId,
        conflict: const Conflict(
          itemCode: 'item-a',
          clientRevision: 1,
          serverRevision: 2,
          serverPayloadJson: null,
          clientPayloadJson: null,
        ),
      );
      await store.resolveConflict('conflict-$_jobId-item-a-1');

      await store.clearAccountData();

      expect(await _count(store.db, 'sync_conflicts'), 0);
    });

    test('sign-out cleanup provider wipes the bound store', () async {
      final container = ProviderContainer(
        overrides: [offlineStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);
      await store.bindScope(_scopeA);
      await store.saveCleanChecklist(fixtures.checklist());

      await container.read(technicianSignOutCleanupProvider)();

      expect(await _count(store.db, 'local_store'), 0);
    });
  });

  group('fromSession', () {
    const user = User(
      id: 'tech-1',
      email: 'tech@truereport.test',
      displayName: 'Tech',
      platformAdmin: false,
      totpEnabled: false,
    );
    Session session({
      String? activeOrganisationId,
      String? activeWorkshopId,
      List<Membership> memberships = const <Membership>[],
    }) => Session(
      accessToken: 'a',
      refreshToken: 'r',
      user: user,
      memberships: memberships,
      activeOrganisationId: activeOrganisationId,
      activeWorkshopId: activeWorkshopId,
    );

    test('maps the active branch, its organisation and the user', () {
      final scope = OfflineScope.fromSession(
        session(activeOrganisationId: 'org-1', activeWorkshopId: 'ws-1'),
      );
      expect(scope, _scopeA);
    });

    test('falls back to the branch membership organisation', () {
      final scope = OfflineScope.fromSession(
        session(
          activeWorkshopId: 'ws-1',
          memberships: const <Membership>[
            Membership(
              workshopId: 'ws-1',
              workshopName: 'Branch',
              role: Role.technician,
              organisationId: 'org-1',
            ),
          ],
        ),
      );
      expect(scope?.organisationId, 'org-1');
    });

    test('signed out or missing branch/user binds nothing', () {
      expect(OfflineScope.fromSession(null), isNull);
      expect(OfflineScope.fromSession(session()), isNull);
    });

    test('branch switch keeps the account key; account change does not', () {
      final atA = OfflineScope.fromSession(
        session(activeOrganisationId: 'org-1', activeWorkshopId: 'ws-1'),
      )!;
      final otherBranch = OfflineScope.fromSession(
        session(activeOrganisationId: 'org-1', activeWorkshopId: 'ws-9'),
      )!;
      final otherAccount = OfflineScope.fromSession(
        session(activeOrganisationId: 'org-2', activeWorkshopId: 'ws-2'),
      )!;
      expect(otherBranch.accountKey, atA.accountKey);
      expect(otherAccount.accountKey, isNot(atA.accountKey));
    });
  });

  group('sync', () {
    test('drains only the active scope and retains the other', () async {
      final api = _RecordingApi();
      final service = SyncService(api, store);

      await store.bindScope(_scopeA);
      await _seedAssessment(store, 'item-a');

      await store.bindScope(_scopeB);
      await _seedAssessment(store, 'item-b');

      final report = await service.syncAll();

      expect(report.synced, 1);
      expect(api.syncedItems, <String>['item-b']);
      // Scope A's operation was never sent and is still queued.
      await store.bindScope(_scopeA);
      final retained = await store.pendingOperations();
      expect(retained, hasLength(1));
      expect(retained.single.payload['itemCode'], 'item-a');
    });
  });
}
