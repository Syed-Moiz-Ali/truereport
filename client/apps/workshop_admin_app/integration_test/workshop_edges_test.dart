/// FULLTEST S7 workshop edges, executed inside the app.
///
/// Seeds an FT- fixture through the API, signs in through the shared real
/// form, opens the FT- job and pins the review/publish gates that the
/// served state produces. Steps that cannot be automated are recorded with
/// a reason in docs/qa/fulltest/E2E.md.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:workshop_admin_app/main.dart' as app;
import 'package:workshop_admin_app/src/admin_router.dart';

import 'support/seed.dart';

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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'workshop: sign in -> FT- job record -> review and publish gates',
    (tester) async {
      expect(e2ePassword, isNotEmpty, reason: 'pass -E2EPassword');
      final edges = await seedEdges();
      addTearDown(() => cleanupEdges(edges));

      await app.main();
      await tester.pumpAndSettle();

      // Real UI sign-in through the shared form.
      await _pumpUntil(tester, find.byKey(const Key('sign-in-email')));
      await tester.enterText(
        find.byKey(const Key('sign-in-email')),
        workshopEmail,
      );
      await tester.enterText(
        find.byKey(const Key('sign-in-password')),
        e2ePassword,
      );
      await tester.tap(find.byKey(const Key('sign-in-submit')));
      await _pumpUntil(
        tester,
        find.byKey(const Key('overview-needs-you-stats')),
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );

      // The FT- job record is served to its workshop admin.
      container.read(adminRouterProvider).go('/workshop/jobs/${edges.jobId}');
      await _pumpUntil(tester, find.textContaining(edges.vehiclePlate));

      // Review: the FT- job has no technician submission yet, so the served
      // state is pinned instead of pretending an approval happened.
      container
          .read(adminRouterProvider)
          .go('/workshop/jobs/${edges.jobId}/review');
      await _pumpUntil(tester, find.byKey(const Key('review-back')));

      // Publish: either a link surface (already published) or the blocked
      // banner (not ready) is served - never a blank page.
      container
          .read(adminRouterProvider)
          .go('/workshop/jobs/${edges.jobId}/publish');
      await _pumpUntil(tester, find.byKey(const Key('publish-back')));
      expect(
        find.byKey(const Key('publish-link-surface')).evaluate().isNotEmpty ||
            find
                .byKey(const Key('publish-blocked-banner'))
                .evaluate()
                .isNotEmpty,
        isTrue,
        reason: 'publish shows its served state',
      );
    },
  );
}
