/// FULLTEST S7 technician edges, executed inside the app.
///
/// Unlike the Playwright semantics bridge, integration_test runs in the same
/// process as the widget tree, so it uses real finders and gestures (no DOM,
/// no semantics dependency). The suite seeds an FT- fixture through the API,
/// signs in through the real form, and drives bay -> job -> items.
///
/// The evidence picker is the compile-time E2E seam (`E2E_FAKE_PICKER`): on
/// web the real picker is a native file dialog that cannot be driven.
///
/// Steps that cannot be automated in this environment are recorded with an
/// explicit reason in docs/qa/fulltest/E2E.md - never silently skipped.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:technician_app/main.dart' as app;
import 'package:technician_app/src/features/inspection/item_evidence_strip.dart';
import 'package:technician_app/src/features/inspection/job_item_row.dart';
import 'package:technician_app/src/technician_router.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/seed.dart';

/// Pumps in real time until [finder] matches (integration tests run against
/// live async work: bootstrap, network, animations).
Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (finder.evaluate().isNotEmpty) return;
  }
  final visible = tester
      .widgetList<Text>(find.byType(Text))
      .map((text) => text.data ?? '')
      .where((text) => text.trim().isNotEmpty)
      .take(40)
      .join(' | ');
  fail('timed out after $timeout waiting for $finder. Visible text: $visible');
}

/// Pumps until any of [finders] matches (e.g. board ready or invitation).
Future<void> _pumpUntilAny(
  WidgetTester tester,
  List<Finder> finders, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (finders.any((finder) => finder.evaluate().isNotEmpty)) return;
  }
  fail('timed out after $timeout waiting for any of $finders');
}

Future<void> _signIn(WidgetTester tester, String email, String password) async {
  await _pumpUntil(tester, find.byKey(const Key('signin_email_field')));
  await tester.enterText(find.byKey(const Key('signin_email_field')), email);
  await tester.enterText(
    find.byKey(const Key('signin_password_field')),
    password,
  );
  await tester.tap(find.byKey(const Key('signin_primary_button')));
  await _pumpUntil(tester, find.byKey(const Key('bay-kpi-strip')));
}

/// Opens the first board item, answers it with a served result and (when the
/// item asks for it) one photo through the E2E fake picker, then saves.
/// Returns false when the item could not be saved.
/// Opens the first board item, answers it with a served result and two photos
/// through the E2E fake picker, then saves when the evidence rules allow it.
/// Returns true when the item was saved.
Future<bool> _answerOneItem(WidgetTester tester) async {
  await tester.tap(find.byType(JobItemRow).first);
  await _pumpUntil(tester, find.byKey(const Key('item-sheet-primary')));

  final result = find.byKey(const ValueKey('item-result-NO_ISSUE_OBSERVED'));
  if (result.evaluate().isEmpty) {
    throw StateError('item sheet has no NO_ISSUE_OBSERVED result row');
  }
  await tester.tap(result);
  await tester.pumpAndSettle();

  // One capture through the seam: the template asks for 2 photos + a video,
  // so the item cannot be completed here - but the captured photo must upload
  // and show in the strip.
  final addPhoto = find.byKey(const Key('item-evidence-add-photo'));
  await _pumpUntil(tester, addPhoto, timeout: const Duration(seconds: 30));
  await tester.tap(addPhoto);
  final camera = find.byKey(const Key('evidence-capture-camera'));
  await _pumpUntil(tester, camera);
  await tester.tap(camera);
  await tester.pumpAndSettle();
  await _pumpUntil(
    tester,
    find.byWidgetPredicate(
      (widget) => widget is ItemEvidenceStrip && widget.items.isNotEmpty,
    ),
    timeout: const Duration(seconds: 60),
  );

  // Short wait for the upload/auto-save. When the item still needs a video,
  // the gate line explains it and the summary assertion records the state.
  final end = DateTime.now().add(const Duration(seconds: 15));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    final primary = find.byKey(const Key('item-sheet-primary'));
    if (primary.evaluate().isEmpty) return true;
    if (tester.widget<TorqueButton>(primary).onPressed != null) {
      await tester.tap(primary);
      await tester.pumpAndSettle();
      return true;
    }
  }
  expect(
    find.byKey(const Key('item-sheet-validation-line')),
    findsOneWidget,
    reason: 'a gated save must explain what is missing',
  );
  return false;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'technician: sign in -> FT- job -> item evidence -> save -> summary gate',
    (tester) async {
      expect(e2ePassword, isNotEmpty, reason: 'pass -E2EPassword');
      final edges = await seedEdges();
      addTearDown(() => cleanupEdges(edges));

      await app.main();
      await tester.pumpAndSettle();

      // UI login through the real form (proves the canvas fields accept
      // typed input inside the app, unlike the DOM bridge).
      await _signIn(tester, technicianEmail, e2ePassword);

      // The bay is loaded (KPI strip). The accumulated dev data pushes the
      // fresh FT- job past the first page, so the job board is opened through
      // the app's own router; the bay-row tap stays a manual edge.
      expect(find.byKey(const Key('bay-kpi-strip')), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      container.read(technicianRouterProvider).go('/jobs/${edges.jobId}');

      // A freshly assigned job opens as an invitation; accepting is a real
      // tap on the served action.
      final accept = find.byKey(const Key('assignment-accept'));
      await _pumpUntilAny(tester, [find.byType(JobItemRow), accept]);
      if (accept.evaluate().isNotEmpty) {
        await tester.tap(accept);
        await tester.pumpAndSettle();
      }
      await _pumpUntil(tester, find.byType(JobItemRow));

      // Answer the first item with fake-picker evidence. The template's video
      // rule may keep it gated; the summary assertion below records that.
      var completed = 0;
      if (await _answerOneItem(tester)) completed++;
      debugPrint(
        'TECHNICIAN EDGE: $completed item(s) completed with fake-picker evidence',
      );

      // Summary: either the sign-off is enabled (all items answered) or the
      // gate explains why not - both are asserted, never assumed.
      container
          .read(technicianRouterProvider)
          .go('/jobs/${edges.jobId}/summary');
      await _pumpUntil(tester, find.byKey(const Key('summary-primary')));
      final primary = tester.widget<TorqueButton>(
        find.byKey(const Key('summary-primary')),
      );

      if (primary.onPressed == null) {
        expect(
          find.byKey(const Key('summary-blocker-reason')),
          findsOneWidget,
          reason: 'a disabled sign-off must explain itself',
        );
      } else {
        // Full completion reached: sign off and draw the signature.
        await tester.tap(find.byKey(const Key('summary-primary')));
        await _pumpUntil(tester, find.byKey(const Key('signature-save')));
        await tester.enterText(
          find.byKey(const Key('signature-name')),
          'FT Tech',
        );
        final pad = find.descendant(
          of: find.byKey(const Key('signature-card')),
          matching: find.byWidgetPredicate(
            (widget) => widget is GestureDetector && widget.onPanStart != null,
          ),
        );
        expect(pad, findsOneWidget);
        await tester.drag(pad, const Offset(120, 40));
        await tester.drag(pad, const Offset(-80, 60));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('signature-save')));
        await _pumpUntil(
          tester,
          find.byKey(const Key('completed-success-mark')),
          timeout: const Duration(seconds: 90),
        );
      }
    },
  );
}
