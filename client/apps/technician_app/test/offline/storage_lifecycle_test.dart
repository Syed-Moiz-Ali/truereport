/// T-05: storage quota, synced-artifact eviction, post-confirm cleanup,
/// orphan sweep and the low-storage indicator, against a real in-memory
/// Drift store.
library;

import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/shell/shell_sync_status.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_scope.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/storage_lifecycle.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

const OfflineScope _scope = OfflineScope(
  organisationId: 'org-1',
  workshopId: 'ws-1',
  userId: 'tech-1',
);

class _RecordingApi implements TechnicianApi {
  @override
  Future<SyncResult> sync(String jobId, SyncRequest request) async {
    return const SyncResult(applied: 1, conflicts: [], jobVersion: 1);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

void main() {
  late OfflineDatabase db;
  late OfflineStore store;

  setUp(() {
    db = OfflineDatabase(NativeDatabase.memory());
    store = OfflineStore(db)..setScope(_scope);
  });

  tearDown(() => db.close());

  Future<String> seedEvidence({
    required String jobId,
    int size = 50,
    bool received = false,
    int? createdAt,
  }) async {
    final queued = await store.queueEvidence(
      jobId: jobId,
      itemId: 'item-1',
      bytes: Uint8List(size),
      mimeType: 'image/jpeg',
      sha256: 'sha-$jobId-$size',
      clean: true,
    );
    if (received) await store.markEvidenceReceived(queued.id);
    if (createdAt != null) {
      await db.customStatement(
        'UPDATE evidence_blobs SET created_at = ? WHERE evidence_id = ?',
        [createdAt, queued.id],
      );
    }
    return queued.id;
  }

  Future<int> evidenceCount(String jobId) async {
    final row = await db
        .customSelect(
          'SELECT COUNT(*) AS c FROM evidence_blobs WHERE job_id = ?',
          variables: [drift.Variable.withString(jobId)],
        )
        .getSingle();
    return row.data['c'] as int;
  }

  Future<int> operationCount() async {
    final row = await db
        .customSelect('SELECT COUNT(*) AS c FROM sync_operations')
        .getSingle();
    return row.data['c'] as int;
  }

  Future<String?> meta(String key) async {
    final rows = await db
        .customSelect(
          'SELECT value FROM offline_meta WHERE key = ?',
          variables: [drift.Variable.withString(key)],
        )
        .get();
    return rows.isEmpty ? null : rows.first.data['value'] as String;
  }

  group('quota and eviction', () {
    test('usage measures the offline database contents', () async {
      await seedEvidence(jobId: 'job-a', size: 120);
      final usage = await StorageLifecycle(store).readUsage();
      expect(usage.usedBytes, greaterThanOrEqualTo(120));
      expect(usage.limitBytes, technicianStorageQuotaMb * storageBytesPerMb);
      expect(usage.isOverQuota, isFalse);
      expect(usage.isLow, isFalse);
    });

    test(
      'evicts only synced artifacts, oldest first, never unsynced',
      () async {
        await seedEvidence(jobId: 'job-old', createdAt: 1, received: true);
        await seedEvidence(jobId: 'job-new', createdAt: 2, received: true);
        await seedEvidence(jobId: 'job-unsynced', createdAt: 3);
        final lifecycle = StorageLifecycle(store, quotaBytes: 100);

        final result = await lifecycle.enforceQuota();

        expect(result.evicted, isTrue);
        expect(await evidenceCount('job-old'), 0);
        expect(await evidenceCount('job-new'), 0);
        expect(await evidenceCount('job-unsynced'), 1);
        expect(await operationCount(), 1, reason: 'the queue is never evicted');
        expect(result.freedBytes, 100);
      },
    );

    test('stops as soon as usage is under the eviction target', () async {
      await seedEvidence(
        jobId: 'job-old',
        size: 60,
        createdAt: 1,
        received: true,
      );
      await seedEvidence(
        jobId: 'job-new',
        size: 60,
        createdAt: 2,
        received: true,
      );
      final lifecycle = StorageLifecycle(store, quotaBytes: 100);

      final result = await lifecycle.enforceQuota();

      expect(result.removedArtifacts, 1);
      expect(await evidenceCount('job-old'), 0);
      expect(await evidenceCount('job-new'), 1);
    });

    test('active job evidence is pinned by its queued work', () async {
      await seedEvidence(jobId: 'job-active', received: true);
      await store.saveCleanAssessmentLocally(
        jobId: 'job-active',
        itemCode: 'brake_pads_front',
        request: const AssessmentRequest(
          baseVersion: 0,
          clientRevision: 1,
          resultCode: 'PASS',
          score: 90,
        ),
        assessment: const <String, dynamic>{'itemCode': 'brake_pads_front'},
      );
      final lifecycle = StorageLifecycle(store, quotaBytes: 10);

      final result = await lifecycle.enforceQuota();

      expect(result.evicted, isFalse);
      expect(await evidenceCount('job-active'), 1);
      expect(result.usage.isLow, isTrue, reason: 'pressure is surfaced');
    });

    test('resolved conflicts are evictable, open ones retained', () async {
      for (final entry in <String, String>{
        'conflict-open': 'OPEN',
        'conflict-done': 'RESOLVED',
      }.entries) {
        await db.customStatement(
          'INSERT INTO sync_conflicts '
          '(id, job_id, item_code, client_revision, server_revision, '
          'server_payload_json, client_payload_json, state, created_at, '
          'updated_at, organisation_id, workshop_id, user_id) '
          'VALUES (?, ?, ?, 1, 2, ?, ?, ?, 1, 1, ?, ?, ?)',
          [
            entry.key,
            'job-x',
            'item-1',
            's' * 60,
            'c' * 60,
            entry.value,
            _scope.organisationId,
            _scope.workshopId,
            _scope.userId,
          ],
        );
      }
      final lifecycle = StorageLifecycle(store, quotaBytes: 100);

      final result = await lifecycle.enforceQuota();

      expect(result.evicted, isTrue);
      final kept = await db.customSelect('SELECT id FROM sync_conflicts').get();
      expect(kept.map((row) => row.data['id']), <String>['conflict-open']);
    });

    test('eviction is recorded and idempotent', () async {
      await seedEvidence(jobId: 'job-a', size: 120, received: true);
      final lifecycle = StorageLifecycle(store, quotaBytes: 100);

      final first = await lifecycle.enforceQuota();
      final second = await lifecycle.enforceQuota();

      expect(first.removedArtifacts, 1);
      expect(second.removedArtifacts, 0);
      expect(await meta('storage_evicted_artifacts'), '1');
      expect(await meta('storage_evicted_bytes'), '120');
      expect(await meta('storage_last_eviction_at'), isNotNull);
    });
  });

  group('post-confirm cleanup', () {
    test('removes synced artifacts but keeps the report snapshot', () async {
      await seedEvidence(jobId: 'job-9', size: 50, received: true);
      await db.customStatement(
        'INSERT INTO guide_blobs (job_id, item_id, content_type, bytes, '
        'organisation_id, workshop_id, user_id) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [
          'job-9',
          'item-1',
          'image/png',
          Uint8List(20),
          _scope.organisationId,
          _scope.workshopId,
          _scope.userId,
        ],
      );
      for (final key in <String>[
        'clean_evidence:job-9:item-1',
        'clean_checklist:job-9',
      ]) {
        await db.customStatement(
          'INSERT INTO local_store (key, value, updated_at, organisation_id, '
          'workshop_id, user_id) VALUES (?, ?, 1, ?, ?, ?)',
          [
            key,
            'x' * 30,
            _scope.organisationId,
            _scope.workshopId,
            _scope.userId,
          ],
        );
      }
      final lifecycle = StorageLifecycle(store);

      final result = await lifecycle.cleanupSyncedJob('job-9');

      expect(result.keptBecausePending, isFalse);
      expect(result.removedArtifacts, 3);
      expect(result.freedBytes, 100);
      expect(await evidenceCount('job-9'), 0);
      final remaining = await db
          .customSelect('SELECT key FROM local_store ORDER BY key')
          .get();
      expect(remaining.map((row) => row.data['key']), <String>[
        'clean_checklist:job-9',
      ]);
      expect(await meta('storage_cleaned_artifacts'), '3');
      final again = await lifecycle.cleanupSyncedJob('job-9');
      expect(again.removedArtifacts, 0, reason: 'idempotent');
    });

    test('keeps a job that still has queued work', () async {
      await seedEvidence(jobId: 'job-9', received: false);
      final lifecycle = StorageLifecycle(store);

      final result = await lifecycle.cleanupSyncedJob('job-9');

      expect(result.keptBecausePending, isTrue);
      expect(await evidenceCount('job-9'), 1);
      expect(await operationCount(), 1);
    });

    test('sync drain cleans a settled job end to end', () async {
      await seedEvidence(jobId: 'job-9', received: true);
      await store.saveCleanAssessmentLocally(
        jobId: 'job-9',
        itemCode: 'brake_pads_front',
        request: const AssessmentRequest(
          baseVersion: 0,
          clientRevision: 1,
          resultCode: 'PASS',
          score: 90,
        ),
        assessment: const <String, dynamic>{'itemCode': 'brake_pads_front'},
      );
      final service = SyncService(_RecordingApi(), store);

      await service.syncAll();

      expect(await evidenceCount('job-9'), 0);
      expect(await operationCount(), 0);
    });
  });

  group('orphan sweep', () {
    test('drops unreachable artifacts, keeps queued and confirmed ones', () async {
      final orphanId = await seedEvidence(jobId: 'job-orphan');
      await store.removeOperation('evidence-$orphanId');
      await seedEvidence(jobId: 'job-confirmed', received: true);
      await seedEvidence(jobId: 'job-queued');
      for (final jobId in <String>['job-orphan', 'job-cached', 'job-queued']) {
        await db.customStatement(
          'INSERT INTO guide_blobs (job_id, item_id, content_type, bytes, '
          'organisation_id, workshop_id, user_id) VALUES (?, ?, ?, ?, ?, ?, ?)',
          [
            jobId,
            'item-1',
            'image/png',
            Uint8List(5),
            _scope.organisationId,
            _scope.workshopId,
            _scope.userId,
          ],
        );
      }
      await db.customStatement(
        'INSERT INTO local_store (key, value, updated_at, organisation_id, '
        'workshop_id, user_id) VALUES (?, ?, 1, ?, ?, ?)',
        [
          'clean_checklist:job-cached',
          '{}',
          _scope.organisationId,
          _scope.workshopId,
          _scope.userId,
        ],
      );
      final lifecycle = StorageLifecycle(store);

      final removed = await lifecycle.sweepOrphanedArtifacts();

      expect(removed, 2, reason: 'orphan evidence + guide of the dropped job');
      expect(await evidenceCount('job-orphan'), 0);
      expect(await evidenceCount('job-confirmed'), 1);
      expect(await evidenceCount('job-queued'), 1);
      final guides = await db
          .customSelect('SELECT job_id FROM guide_blobs ORDER BY job_id')
          .get();
      expect(guides.map((row) => row.data['job_id']), <String>[
        'job-cached',
        'job-queued',
      ]);
      expect(await lifecycle.sweepOrphanedArtifacts(), 0, reason: 'idempotent');
    });
  });

  group('low-storage indicator', () {
    test('low storage keeps the shell status non-empty', () {
      const idle = ShellSyncStatus(
        offline: false,
        syncing: false,
        queued: 0,
        conflicts: 0,
      );
      const low = ShellSyncStatus(
        offline: false,
        syncing: false,
        queued: 0,
        conflicts: 0,
        lowStorage: true,
      );
      expect(idle.isEmpty, isTrue);
      expect(low.isEmpty, isFalse);
    });

    testWidgets('the strip shows the existing data-storage label', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTorqueTheme(AppTheme.light),
          home: UiStringsScope(
            strings: UiStrings.fromMessages(const <String, String>{
              'technicianSyncTitle': 'Sync',
              'technicianDataStorage': 'Data storage',
            }),
            child: const Scaffold(
              body: ShellSyncStatusStrip(
                status: ShellSyncStatus(
                  offline: false,
                  syncing: false,
                  queued: 0,
                  conflicts: 0,
                  lowStorage: true,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Data storage'), findsOneWidget);
    });
  });
}
