import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/models.dart';

import '../support/transfer_support.dart';

void main() {
  testWidgets('transfer card only for an active technician that is not me', (
    tester,
  ) async {
    await pumpTransferDossier(tester);
    expect(find.byKey(const Key('staff-transfer-card')), findsOneWidget);

    await pumpTransferDossier(tester, memberId: 'admin-1');
    expect(find.byKey(const Key('staff-transfer-card')), findsNothing);
  });

  testWidgets(
    'sheet shows the outstanding review and warns when work is open',
    (tester) async {
      await pumpTransferDossier(tester);
      await openTransferSheet(tester);

      expect(find.byKey(const Key('staff-transfer-sheet')), findsOneWidget);
      expect(find.byKey(const Key('transfer-outstanding')), findsOneWidget);
      expect(find.text('2 open'), findsOneWidget);
      expect(find.text('1 in progress'), findsOneWidget);
      expect(find.text('1 pending review'), findsOneWidget);
      expect(
        find.byKey(const Key('transfer-outstanding-warning')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('transfer-target-branch-2')), findsOneWidget);
      // The current branch is never a destination.
      expect(find.byKey(const Key('transfer-target-ws-1')), findsNothing);
    },
  );

  testWidgets('quiet technician shows the empty outstanding state', (
    tester,
  ) async {
    await pumpTransferDossier(
      tester,
      api: TransferApi(summary: fixtureTransferQuietSummary),
    );
    await openTransferSheet(tester);
    expect(find.text('No open assignments'), findsOneWidget);
    expect(find.byKey(const Key('transfer-outstanding-warning')), findsNothing);
  });

  testWidgets('summary loading state is not blank', (tester) async {
    final never = Completer<TransferSummary>();
    await pumpTransferDossier(
      tester,
      api: TransferApi(summaryBuilder: () => never.future),
    );
    await openTransferSheet(tester);
    expect(find.byKey(const Key('transfer-summary-loading')), findsOneWidget);
  });

  testWidgets('summary error state is not blank', (tester) async {
    await pumpTransferDossier(
      tester,
      api: TransferApi(summaryBuilder: () async => throw Exception('boom')),
    );
    await openTransferSheet(tester);
    expect(find.byKey(const Key('transfer-summary-error')), findsOneWidget);
  });

  testWidgets('no destination disables the action', (tester) async {
    await pumpTransferDossier(
      tester,
      api: TransferApi(
        branches: const <TransferBranch>[
          TransferBranch(id: 'ws-1', name: 'Al Rashid Motors — Dubai'),
        ],
      ),
    );
    await openTransferSheet(tester);
    expect(find.byKey(const Key('transfer-no-targets')), findsOneWidget);
  });

  testWidgets('reason is required before the transfer is sent', (tester) async {
    final api = await pumpTransferDossier(tester);
    await openTransferSheet(tester);
    await tester.tap(find.byKey(const Key('transfer-target-branch-2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('transfer-submit')));
    await tester.pumpAndSettle();

    expect(find.text('A reason is required.'), findsOneWidget);
    expect(api.calls, isEmpty);
  });

  testWidgets('successful transfer confirms and names the audit entry', (
    tester,
  ) async {
    final api = await pumpTransferDossier(tester);
    await openTransferSheet(tester);
    await tester.tap(find.byKey(const Key('transfer-target-branch-2')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('transfer-reason')),
      'Move to Marina',
    );
    await tester.tap(find.byKey(const Key('transfer-submit')));
    await tester.pumpAndSettle();

    expect(api.calls, <({String userId, String workshopId, String reason})>[
      (userId: 'tech-1', workshopId: 'branch-2', reason: 'Move to Marina'),
    ]);
    expect(find.byKey(const Key('transfer-success')), findsOneWidget);
    expect(find.text('Audit history'), findsWidgets);
    expect(find.textContaining('Move to Marina'), findsOneWidget);
  });

  testWidgets('server failure keeps the sheet open with an error banner', (
    tester,
  ) async {
    await pumpTransferDossier(
      tester,
      api: TransferApi(transferError: Exception('nope')),
    );
    await openTransferSheet(tester);
    await tester.tap(find.byKey(const Key('transfer-target-branch-2')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('transfer-reason')), 'why');
    await tester.tap(find.byKey(const Key('transfer-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('transfer-error')), findsOneWidget);
    expect(find.byKey(const Key('staff-transfer-sheet')), findsOneWidget);
  });
}
