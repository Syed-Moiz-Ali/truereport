/// FULLTEST S7 technician edges, executed inside the app.
///
/// Unlike the Playwright semantics bridge, integration_test runs in the same
/// process as the widget tree, so it uses real finders and gestures (no DOM,
/// no semantics dependency). The suite seeds an FT- fixture through the API,
/// signs in through the real form, and drives the bay -> job -> item flow.
///
/// Steps that cannot be automated in this environment are recorded with an
/// explicit reason in docs/qa/fulltest/E2E.md - never silently skipped.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:technician_app/main.dart' as app;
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'technician: sign in -> bay -> open FT- job -> open item -> result gate',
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

      // Open the first item sheet.
      await tester.tap(find.byType(JobItemRow).first);
      await _pumpUntil(tester, find.byKey(const Key('item-sheet-primary')));

      // Selecting a served result is a real gesture on the row.
      final resultRow = find.byKey(
        const ValueKey('item-result-NO_ISSUE_OBSERVED'),
      );
      expect(resultRow, findsOneWidget);
      await tester.tap(resultRow);
      await tester.pumpAndSettle();

      // With no evidence attached the save primary stays gated; the exact
      // reason line is the observed behaviour this edge records.
      final primary = tester.widget<TorqueButton>(
        find.byKey(const Key('item-sheet-primary')),
      );
      expect(primary.onPressed, isNull);
      expect(
        find.byKey(const Key('item-sheet-validation-line')),
        findsOneWidget,
      );
    },
  );
}
