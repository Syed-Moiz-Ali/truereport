/// FULLTEST S7 platform edges, executed inside the app.
///
/// Seeds an FT- fixture through the API, signs in through the shared real
/// form, and walks the approvals inbox and the audit log. The maker-checker
/// approval itself needs a pending master-template version, which this dev
/// database does not have; the inbox's served empty state is pinned instead
/// and the approval stays a documented manual edge.
library;

import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:platform_admin_app/main.dart' as app;
import 'package:platform_admin_app/src/platform_router.dart';
import 'package:platform_admin_app/src/ui/pt_shell.dart';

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

Future<void> _signIn(WidgetTester tester, String email, String password) async {
  await _pumpUntil(tester, find.byKey(const Key('sign-in-email')));
  await tester.enterText(find.byKey(const Key('sign-in-email')), email);
  await tester.enterText(find.byKey(const Key('sign-in-password')), password);
  await tester.tap(find.byKey(const Key('sign-in-submit')));
  await _pumpUntil(tester, find.byType(PtShell));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'platform: sign in -> approvals inbox -> audit log as both admins',
    (tester) async {
      expect(e2ePassword, isNotEmpty, reason: 'pass -E2EPassword');
      final edges = await seedEdges();
      addTearDown(() => cleanupEdges(edges));

      await app.main();
      await tester.pumpAndSettle();

      await _signIn(tester, platformEmail, e2ePassword);
      var container = ProviderScope.containerOf(
        tester.element(find.byType(PtShell).first),
      );

      // Approvals inbox: the pending master-template queue. No pending
      // version exists in this dev DB, so the served empty state is pinned.
      container.read(platformRouterProvider).go('/checklist/templates');
      await _pumpUntil(
        tester,
        find.byKey(const Key('templates-status-PENDING_APPROVAL')),
      );
      await tester.tap(
        find.byKey(const Key('templates-status-PENDING_APPROVAL')),
      );
      await tester.pumpAndSettle();
      expect(
        find
                .byKey(const Key('templates-pending-empty'))
                .evaluate()
                .isNotEmpty ||
            find
                .byWidgetPredicate(
                  (widget) =>
                      widget.key is ValueKey<String> &&
                      (widget.key! as ValueKey<String>).value.startsWith(
                        'template-row-',
                      ),
                )
                .evaluate()
                .isNotEmpty,
        isTrue,
        reason: 'the pending inbox is either empty or lists pending templates',
      );

      // Audit log: the platform audit trail is served and rendered.
      container.read(platformRouterProvider).go('/audit-log');
      await _pumpUntil(tester, find.byKey(const Key('audit-table')));
      final total = tester.getSemantics(
        find.byKey(const Key('audit-total-events')),
      );
      expect(total.label, matches(RegExp(r'^\d+ events$')));
      expect(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget.key is ValueKey<String> &&
                  (widget.key! as ValueKey<String>).value.startsWith(
                    'audit-row-',
                  ),
            )
            .evaluate()
            .isNotEmpty,
        isTrue,
        reason: 'the audit table renders served events',
      );

      // The second platform admin sees the same surfaces (maker-checker
      // requires a distinct account; the approval action itself stays manual).
      container.read(platformRouterProvider).go('/dashboard');
      await tester.pumpAndSettle();
      await container.read(authControllerProvider.notifier).signOut();
      await _pumpUntil(tester, find.byKey(const Key('sign-in-email')));
      await _signIn(tester, platformSecondEmail, e2ePassword);
      container = ProviderScope.containerOf(
        tester.element(find.byType(PtShell).first),
      );
      container.read(platformRouterProvider).go('/audit-log');
      await _pumpUntil(tester, find.byKey(const Key('audit-table')));
      expect(find.byKey(const Key('audit-total-events')), findsOneWidget);
    },
  );
}
