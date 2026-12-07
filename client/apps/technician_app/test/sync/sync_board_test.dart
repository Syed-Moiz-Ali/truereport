/// Presentational tests for Pit Lane SyncView and ConflictView states.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/features/sync/conflict_view.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/features/sync/sync_view.dart';
import 'package:technician_app/src/ui/pit.dart';

void main() {
  testWidgets('SyncView renders loading skeleton and error with retry', (
    tester,
  ) async {
    var retried = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SyncView(
          title: 'Sync',
          subtitle: '0 changes on this phone',
          backTooltip: 'Back',
          onBack: () {},
          loading: true,
          hasError: false,
          errorTitle: 'Error',
          errorBody: 'Try again.',
          retryLabel: 'Retry',
          onRetryLoad: () => retried++,
          totalCount: 0,
          waitingLabel: 'Waiting to sync',
          oldestLabel: null,
          syncStatusLabel: 'Online',
          syncStatusTone: PitTone.success,
          syncNowLabel: 'Sync now',
          canSync: false,
          syncing: false,
          onSyncNow: () {},
          conflictsCount: 0,
          conflictsMessage: '',
          reviewLabel: 'Review',
          onReviewConflicts: null,
          groups: const [],
          allClearMessage: 'Everything is synced',
          backLabel: 'Back',
          openItemLabel: 'Open item',
          retryItemLabel: 'Retry',
        ),
      ),
    );
    expect(find.byType(PitSkeleton), findsWidgets);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SyncView(
          title: 'Sync',
          subtitle: '0 changes on this phone',
          backTooltip: 'Back',
          onBack: () {},
          loading: false,
          hasError: true,
          errorTitle: 'Error',
          errorBody: 'Try again.',
          retryLabel: 'Retry',
          onRetryLoad: () => retried++,
          totalCount: 0,
          waitingLabel: 'Waiting to sync',
          oldestLabel: null,
          syncStatusLabel: 'Online',
          syncStatusTone: PitTone.success,
          syncNowLabel: 'Sync now',
          canSync: false,
          syncing: false,
          onSyncNow: () {},
          conflictsCount: 0,
          conflictsMessage: '',
          reviewLabel: 'Review',
          onReviewConflicts: null,
          groups: const [],
          allClearMessage: 'Everything is synced',
          backLabel: 'Back',
          openItemLabel: 'Open item',
          retryItemLabel: 'Retry',
        ),
      ),
    );
    expect(find.byType(PitError), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, 1);
  });

  testWidgets('ConflictView renders loading skeleton and error with retry', (
    tester,
  ) async {
    var retried = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ConflictView(
          title: 'Conflict',
          backTooltip: 'Back',
          onBack: () {},
          loading: true,
          hasError: false,
          errorTitle: 'Error',
          errorBody: 'Try again.',
          retryLabel: 'Retry',
          onRetryLoad: () => retried++,
          alreadyResolved: false,
          alreadyResolvedMessage: 'Resolved',
          closeLabel: 'Close',
          itemTitle: '',
          subtitle: '',
          vehicle: '',
          plate: '',
          changedLabel: 'Changed',
          workshopTitle: "Workshop's version",
          yoursTitle: 'Your version',
          fields: const <HumanConflictField>[],
          workshopNote: 'Replaced',
          useWorkshopLabel: "Use the workshop's version",
          laterLabel: 'Decide later',
          onUseWorkshop: null,
          onLater: () {},
        ),
      ),
    );
    expect(find.byType(PitSkeleton), findsWidgets);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ConflictView(
          title: 'Conflict',
          backTooltip: 'Back',
          onBack: () {},
          loading: false,
          hasError: true,
          errorTitle: 'Error',
          errorBody: 'Try again.',
          retryLabel: 'Retry',
          onRetryLoad: () => retried++,
          alreadyResolved: false,
          alreadyResolvedMessage: 'Resolved',
          closeLabel: 'Close',
          itemTitle: '',
          subtitle: '',
          vehicle: '',
          plate: '',
          changedLabel: 'Changed',
          workshopTitle: "Workshop's version",
          yoursTitle: 'Your version',
          fields: const <HumanConflictField>[],
          workshopNote: 'Replaced',
          useWorkshopLabel: "Use the workshop's version",
          laterLabel: 'Decide later',
          onUseWorkshop: null,
          onLater: () {},
        ),
      ),
    );
    expect(find.byType(PitError), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, 1);
  });
}
