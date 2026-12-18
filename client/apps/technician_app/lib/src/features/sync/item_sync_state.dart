import 'package:technician_app/src/offline/offline_models.dart';

/// Per-item sync state shown beside a checklist item or job row (T-04).
///
/// Derived from the local outbox (never from the network): the most severe
/// operation state for the item wins, and an open conflict record always
/// wins because it needs the technician's decision.
enum ItemSyncState { pending, syncing, failed, rejected, conflict }

int _severity(ItemSyncState state) => switch (state) {
  ItemSyncState.pending => 0,
  ItemSyncState.syncing => 1,
  ItemSyncState.failed => 2,
  ItemSyncState.rejected => 3,
  ItemSyncState.conflict => 4,
};

ItemSyncState _merge(ItemSyncState? current, ItemSyncState next) {
  if (current == null) return next;
  return _severity(next) > _severity(current) ? next : current;
}

ItemSyncState _stateOfOperation(SyncOperation operation) =>
    switch (operation.state) {
      'CONFLICT' => ItemSyncState.conflict,
      'REJECTED' => ItemSyncState.rejected,
      'FAILED' => ItemSyncState.failed,
      'SYNCING' => ItemSyncState.syncing,
      _ => ItemSyncState.pending,
    };

String _itemKeyOf(SyncOperation operation) =>
    (operation.payload['itemCode'] ?? operation.payload['itemId'] ?? '')
        .toString()
        .trim();

/// Item-code -> sync state for one job, from queued operations and open
/// conflicts. Pure so the UI mapping is testable without a widget.
Map<String, ItemSyncState> itemSyncStatesFor({
  required String jobId,
  required List<SyncOperation> operations,
  required List<SyncConflictRecord> conflicts,
}) {
  final states = <String, ItemSyncState>{};
  for (final conflict in conflicts) {
    if (!conflict.isOpen || conflict.jobId != jobId) continue;
    states[conflict.itemCode] = _merge(
      states[conflict.itemCode],
      ItemSyncState.conflict,
    );
  }
  for (final operation in operations) {
    if (operation.jobId != jobId || operation.type == 'job_create') continue;
    final itemCode = _itemKeyOf(operation);
    if (itemCode.isEmpty) continue;
    states[itemCode] = _merge(states[itemCode], _stateOfOperation(operation));
  }
  return states;
}

/// Job-id -> sync state for the bay job rows. A job with any queued work
/// reports the most severe state of its operations and conflicts.
Map<String, ItemSyncState> jobSyncStatesFor({
  required List<SyncOperation> operations,
  required List<SyncConflictRecord> conflicts,
}) {
  final states = <String, ItemSyncState>{};
  for (final conflict in conflicts) {
    if (!conflict.isOpen) continue;
    states[conflict.jobId] = _merge(
      states[conflict.jobId],
      ItemSyncState.conflict,
    );
  }
  for (final operation in operations) {
    states[operation.jobId] = _merge(
      states[operation.jobId],
      _stateOfOperation(operation),
    );
  }
  return states;
}
