/// T-04: per-item sync indicators.
///
/// The pure mapping from the local outbox + open conflicts to the state
/// shown on a checklist/job row, and the rendered badge (icon + semantic
/// label, or the sheet chip) for every state.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/job_item_row.dart';
import 'package:technician_app/src/features/sync/item_sync_badge.dart';
import 'package:technician_app/src/features/sync/item_sync_state.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

const Map<String, String> _enBundle = <String, String>{
  'technicianSyncStateWaiting': 'Waiting',
  'technicianSyncStateSyncing': 'Syncing',
  'technicianSyncStateFailed': 'Failed',
  'technicianSyncStateConflict': 'Conflict',
  'jobsRejected': 'Job rejected',
};

SyncOperation _op(
  String state, {
  String jobId = 'job-1',
  String itemCode = 'item-1',
  String type = 'assessment_clean',
  String? itemId,
}) => SyncOperation(
  id: '$type-$jobId-$itemCode',
  jobId: jobId,
  type: type,
  payload: <String, dynamic>{
    if (itemCode.isNotEmpty) 'itemCode': itemCode,
    'itemId': ?itemId,
  },
  state: state,
  attempts: 1,
  lastError: null,
  createdAt: DateTime.utc(2026, 12, 18, 9),
);

SyncConflictRecord _conflict(String itemCode, {String jobId = 'job-1'}) =>
    SyncConflictRecord(
      id: 'conflict-$jobId-$itemCode',
      jobId: jobId,
      itemCode: itemCode,
      clientRevision: 1,
      serverRevision: 2,
      serverPayloadJson: '{}',
      clientPayloadJson: '{}',
      state: 'OPEN',
      createdAt: DateTime.utc(2026, 12, 18, 9),
    );

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));

  group('itemSyncStatesFor', () {
    test('maps every operation state', () {
      for (final (raw, expected) in <(String, ItemSyncState)>[
        ('PENDING', ItemSyncState.pending),
        ('SYNCING', ItemSyncState.syncing),
        ('FAILED', ItemSyncState.failed),
        ('REJECTED', ItemSyncState.rejected),
        ('CONFLICT', ItemSyncState.conflict),
      ]) {
        final states = itemSyncStatesFor(
          jobId: 'job-1',
          operations: [_op(raw)],
          conflicts: const [],
        );
        expect(states['item-1'], expected, reason: raw);
      }
    });

    test('the most severe state wins', () {
      final states = itemSyncStatesFor(
        jobId: 'job-1',
        operations: [
          _op('PENDING', itemCode: 'a'),
          _op('FAILED', itemCode: 'a'),
          _op('SYNCING', itemCode: 'a'),
        ],
        conflicts: const [],
      );
      expect(states['a'], ItemSyncState.failed);
    });

    test('an open conflict record outranks a failed operation', () {
      final states = itemSyncStatesFor(
        jobId: 'job-1',
        operations: [_op('FAILED', itemCode: 'a')],
        conflicts: [_conflict('a')],
      );
      expect(states['a'], ItemSyncState.conflict);
    });

    test('evidence operations count for their item (itemId fallback)', () {
      final states = itemSyncStatesFor(
        jobId: 'job-1',
        operations: [
          _op('FAILED', itemCode: '', itemId: 'a', type: 'evidence_clean'),
        ],
        conflicts: const [],
      );
      expect(states['a'], ItemSyncState.failed);
    });

    test('ignores other jobs and job-create operations', () {
      final states = itemSyncStatesFor(
        jobId: 'job-1',
        operations: [
          _op('FAILED', jobId: 'job-2'),
          _op('FAILED', type: 'job_create', itemCode: ''),
        ],
        conflicts: [_conflict('b', jobId: 'job-2')],
      );
      expect(states, isEmpty);
    });
  });

  group('jobSyncStatesFor', () {
    test('aggregates per job and keeps conflicts on top', () {
      final states = jobSyncStatesFor(
        operations: [
          _op('PENDING', jobId: 'job-1'),
          _op('FAILED', jobId: 'job-1'),
          _op('PENDING', jobId: 'job-2'),
        ],
        conflicts: [_conflict('a', jobId: 'job-2')],
      );
      expect(states['job-1'], ItemSyncState.failed);
      expect(states['job-2'], ItemSyncState.conflict);
    });
  });

  group('badge', () {
    Future<void> pumpRow(WidgetTester tester, ItemSyncState? state) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: JobItemRow(
              item: JobBoardItem(
                itemCode: 'item-1',
                index: 1,
                title: 'Brake pads',
                chipTone: TorqueStatusTone.neutral,
                dotColor: TorquePalette.ink,
                hollow: true,
                syncState: state,
              ),
              nextLabel: 'NEXT',
              onTap: () {},
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('shows one icon per state and none when idle', (tester) async {
      const icons = <ItemSyncState, IconData>{
        ItemSyncState.pending: Icons.schedule,
        ItemSyncState.syncing: Icons.sync,
        ItemSyncState.failed: Icons.error_outline,
        ItemSyncState.rejected: Icons.block,
        ItemSyncState.conflict: Icons.warning_amber_rounded,
      };
      for (final entry in icons.entries) {
        await pumpRow(tester, entry.key);
        expect(
          find.byIcon(entry.value),
          findsOneWidget,
          reason: '${entry.key}',
        );
      }
      await pumpRow(tester, null);
      for (final icon in icons.values) {
        expect(find.byIcon(icon), findsNothing);
      }
    });

    testWidgets('exposes the frozen label as tooltip and semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpRow(tester, ItemSyncState.conflict);
      expect(find.byTooltip('Conflict'), findsOneWidget);
      expect(find.bySemanticsLabel('Conflict'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the sheet variant renders a labelled chip', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ItemSyncBadge(state: ItemSyncState.failed)),
        ),
      );
      expect(find.text('Failed'), findsOneWidget);
      expect(find.byType(TorqueStatusChip), findsOneWidget);
    });
  });
}
