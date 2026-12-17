/// FULLTEST S8: dynamic counters are polite live regions.
///
/// Each test finds the live region, asserts its label carries the localized
/// label plus the value the UI shows, changes the fixture value, and asserts
/// exactly one announcement. The visible text is excluded from semantics, so
/// it never appears as a second, plain label.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/job_header.dart';
import 'package:technician_app/src/features/jobs/bay_live_tile.dart';
import 'package:technician_app/src/features/jobs/bay_top_bar.dart';
import 'package:technician_app/src/features/profile/profile_rows.dart';
import 'package:technician_app/src/features/review/score_grade_block.dart';
import 'package:technician_app/src/features/review/summary_evidence.dart';
import 'package:technician_app/src/features/shell/shell_sync_status.dart';
import 'package:technician_app/src/features/sync/sync_status_strip.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/live_region_probe.dart';

const Map<String, String> _messages = <String, String>{
  'technicianSyncTitle': 'Sync',
  'technicianSyncPendingCount': '{count} waiting to sync',
  'technicianSyncStateQueued': 'Queued',
  'technicianSyncStateFailed': 'Failed',
  'technicianSyncConflictsLabel': 'Conflicts',
  'technicianEvidence': 'Evidence',
};

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Map<String, String> messages = _messages,
}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTorqueTheme(AppTheme.light),
      home: UiStringsScope(
        strings: UiStrings.fromMessages(messages),
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pump();
}

Widget _bayHeader({int jobs = 4, int done = 1, int left = 3, int overdue = 0}) {
  return BayShiftHeader(
    title: 'Bay',
    technicianName: 'Moiz',
    workshopName: 'TrueReport',
    dateLabel: 'Mon 14 Dec',
    filterTooltip: 'Filter',
    notificationsTooltip: 'Notifications',
    filterCount: 0,
    unreadCount: 0,
    kpiLoading: false,
    jobsLabel: 'Jobs',
    jobsCount: jobs,
    doneLabel: 'Done',
    doneCount: done,
    leftLabel: 'Left',
    leftCount: left,
    overdueLabel: 'Overdue',
    overdueCount: overdue,
    onFilter: () {},
    onNotifications: () {},
    onNewJob: () {},
  );
}

BayLiveCarData _liveData({
  int done = 12,
  int total = 30,
  String progress = '12 of 30',
}) {
  return BayLiveCarData(
    id: 'job-1',
    statusLabel: 'Live',
    isLive: true,
    time: '09:30',
    vehicle: 'Toyota Land Cruiser',
    plate: 'AUD-354626',
    customer: 'Ahmed',
    jobRef: 'JOB-1',
    done: done,
    total: total,
    progressText: progress,
    actionLabel: 'Continue',
    openJobLabel: 'Open job',
  );
}

void main() {
  testWidgets(
    'TorqueLiveCounter announces one labelled update and hides the text',
    (tester) async {
      final handle = tester.ensureSemantics();
      final value = ValueNotifier<int>(3);
      addTearDown(value.dispose);
      await _pump(
        tester,
        ValueListenableBuilder<int>(
          valueListenable: value,
          builder: (context, n, _) => TorqueLiveCounter(
            key: const Key('live-counter'),
            label: 'Jobs',
            value: '$n',
            child: Text('$n', key: const Key('visible-value')),
          ),
        ),
      );
      final probe = LiveRegionProbe(tester)..start();

      expectLiveRegion(
        tester,
        find.byKey(const Key('live-counter')),
        'Jobs: 3',
      );
      expect(
        probe.plainLabels(),
        isNot(contains('3')),
        reason: 'the visible Text must be excluded from semantics',
      );

      value.value = 5;
      await tester.pump();

      expect(probe.take(), <String>['Jobs: 5']);
      expectLiveRegion(
        tester,
        find.byKey(const Key('live-counter')),
        'Jobs: 5',
      );
      handle.dispose();
    },
  );

  testWidgets('bay KPI strip counters are live and change once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _bayHeader());
    final probe = LiveRegionProbe(tester)..start();

    final strip = find.byKey(const Key('bay-kpi-strip'));
    expectLiveRegion(
      tester,
      find.descendant(of: strip, matching: find.bySemanticsLabel('Jobs: 4')),
      'Jobs: 4',
    );
    expectLiveRegion(
      tester,
      find.descendant(of: strip, matching: find.bySemanticsLabel('Done: 1')),
      'Done: 1',
    );
    expectLiveRegion(
      tester,
      find.descendant(of: strip, matching: find.bySemanticsLabel('Left: 3')),
      'Left: 3',
    );
    expectLiveRegion(
      tester,
      find.descendant(of: strip, matching: find.bySemanticsLabel('Overdue: 0')),
      'Overdue: 0',
    );

    await _pump(tester, _bayHeader(jobs: 5, left: 4));
    expect(probe.take(), <String>['Jobs: 5', 'Left: 4']);
    handle.dispose();
  });

  testWidgets('sync strip counters are live and change once', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      const SyncStatusStrip(queued: 3, failed: 1, conflicts: 2),
    );
    final probe = LiveRegionProbe(tester)..start();

    final strip = find.byKey(const Key('sync-status-strip'));
    for (final label in <String>['Queued: 3', 'Failed: 1', 'Conflicts: 2']) {
      expectLiveRegion(
        tester,
        find.descendant(of: strip, matching: find.bySemanticsLabel(label)),
        label,
      );
    }

    await _pump(
      tester,
      const SyncStatusStrip(queued: 4, failed: 1, conflicts: 2),
    );
    expect(probe.take(), <String>['Queued: 4']);
    handle.dispose();
  });

  testWidgets('shell sync strip announces "{n} waiting to sync" once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      const ShellSyncStatusStrip(
        status: ShellSyncStatus(
          offline: false,
          syncing: false,
          queued: 3,
          conflicts: 0,
        ),
      ),
    );
    final probe = LiveRegionProbe(tester)..start();

    expect(
      tester
          .getSemantics(find.bySemanticsLabel('3 waiting to sync'))
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );

    await _pump(
      tester,
      const ShellSyncStatusStrip(
        status: ShellSyncStatus(
          offline: false,
          syncing: false,
          queued: 4,
          conflicts: 0,
        ),
      ),
    );
    expect(probe.take(), <String>['4 waiting to sync']);
    handle.dispose();
  });

  testWidgets('bay item progress is a live region and changes once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, BayLiveTile(data: _liveData(), onOpen: () {}));
    final probe = LiveRegionProbe(tester)..start();

    expectLiveRegion(tester, find.bySemanticsLabel('12 of 30'), '12 of 30');
    expect(probe.plainLabels(), isNot(contains('12 of 30')));

    await _pump(
      tester,
      BayLiveTile(
        data: _liveData(done: 13, progress: '13 of 30'),
        onOpen: () {},
      ),
    );
    expect(probe.take(), <String>['13 of 30']);
    handle.dispose();
  });

  testWidgets('job header progress is a live region and changes once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    Widget header(int done) => JobHeader(
      vehicle: 'Toyota Land Cruiser',
      plate: 'AUD-354626',
      meta: 'Ahmed · JOB-1',
      done: done,
      total: 30,
      leading: const SizedBox(width: 44, height: 44),
      progressSemanticLabel: '$done of 30',
    );
    await _pump(tester, header(12));
    final probe = LiveRegionProbe(tester)..start();

    expectLiveRegion(tester, find.bySemanticsLabel('12 of 30'), '12 of 30');

    await _pump(tester, header(13));
    expect(probe.take(), <String>['13 of 30']);
    handle.dispose();
  });

  testWidgets('summary assessed count is live and changes once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const ScoreItemsLine(label: '2 / 5 items assessed'));
    final probe = LiveRegionProbe(tester)..start();

    expectLiveRegion(
      tester,
      find.bySemanticsLabel('2 / 5 items assessed'),
      '2 / 5 items assessed',
    );

    await _pump(tester, const ScoreItemsLine(label: '3 / 5 items assessed'));
    expect(probe.take(), <String>['3 / 5 items assessed']);
    handle.dispose();
  });

  testWidgets('summary evidence count is live and changes once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, SummaryEvidenceSection(total: 2, onViewAll: () {}));
    final probe = LiveRegionProbe(tester)..start();

    expectLiveRegion(
      tester,
      find.bySemanticsLabel('Evidence: 2'),
      'Evidence: 2',
    );

    await _pump(tester, SummaryEvidenceSection(total: 3, onViewAll: () {}));
    expect(probe.take(), <String>['Evidence: 3']);
    handle.dispose();
  });

  testWidgets('inbox unread badge is live and changes once', (tester) async {
    final handle = tester.ensureSemantics();
    Widget rows(int unread) => ProfileSettingsRows(
      languageTitle: 'Language',
      languageValue: null,
      syncTitle: 'Sync',
      syncDetail: 'All synced',
      syncDetailDanger: false,
      inboxTitle: 'Notifications',
      inboxDetail: 'Inbox',
      unreadCount: unread,
      signOutLabel: 'Sign out',
      onSync: () {},
      onInbox: () {},
      onSignOut: () {},
    );

    await _pump(tester, rows(3));
    final probe = LiveRegionProbe(tester)..start();

    expectLiveRegion(
      tester,
      find.bySemanticsLabel('Notifications: 3'),
      'Notifications: 3',
    );

    await _pump(tester, rows(4));
    expect(probe.take(), <String>['Notifications: 4']);
    handle.dispose();
  });
}
