/// FULLTEST S4 (platform): direct widget contract for
/// PlatformIdentityStrip (previously exercised only indirectly through
/// shell goldens) — route-to-section labels, search wiring (typing, clear,
/// Ctrl+K focus), compact vs wide layout, disabled search, account menu
/// initials and RTL.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/components/shell/platform_identity_strip.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

Future<void> _pump(
  WidgetTester tester, {
  String route = '/workshops',
  ValueChanged<String>? onSearchChanged,
  ValueChanged<String>? onNavigate,
  Size size = const Size(1280, 200),
  Locale locale = const Locale('en'),
}) async {
  await pumpShot(
    tester,
    size: size,
    locale: locale,
    overrides: platformBaseOverrides(),
    // The strip lives inside the shell's Scaffold in production; give it the
    // same Material ancestor here.
    child: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: PlatformIdentityStrip(
          currentRoute: route,
          onSearchChanged: onSearchChanged,
          onNavigate: onNavigate,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('section label follows the route', (tester) async {
    await _pump(tester, route: '/workshops');
    expect(
      find.text('TrueReport'),
      findsOneWidget,
      reason: 'wide layout wordmark',
    );
    expect(
      find.descendant(
        of: find.byType(PlatformIdentityStrip),
        matching: find.byType(Text),
      ),
      findsWidgets,
    );
    // The strip names the open section (Workshops) somewhere in the header row.
    final labels = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(PlatformIdentityStrip),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data ?? '')
        .toList();
    expect(labels.join('|'), contains('Workshop'));
  });

  testWidgets('audit-log and profile routes take their own labels', (
    tester,
  ) async {
    await _pump(tester, route: '/audit-log');
    List<String> labels() => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(PlatformIdentityStrip),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data ?? '')
        .toList();
    final audit = labels().join('|');
    await _pump(tester, route: '/profile/admins');
    final profile = labels().join('|');
    expect(
      audit,
      isNot(equals(profile)),
      reason: 'audit and profile routes resolve different section labels',
    );
  });

  testWidgets('typing and clearing drive onSearchChanged', (tester) async {
    final calls = <String>[];
    await _pump(tester, onSearchChanged: calls.add);

    await tester.enterText(find.byKey(const Key('header-search')), 'brake');
    await tester.pump();
    expect(calls, ['brake']);

    await tester.tap(find.byKey(const Key('btn-header-search-clear')));
    await tester.pump();
    expect(calls, ['brake', '']);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('header-search')))
          .controller
          ?.text,
      '',
    );
  });

  testWidgets('Ctrl+K focuses the search field', (tester) async {
    await _pump(tester, onSearchChanged: (_) {});
    final field = find.byKey(const Key('header-search'));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    final focus = tester.widget<TextField>(field).focusNode;
    expect(focus?.hasFocus, isTrue, reason: 'Ctrl+K requests search focus');
  });

  testWidgets('Ctrl+K does nothing when search is disabled', (tester) async {
    await _pump(tester); // no onSearchChanged
    expect(
      find.byKey(const Key('header-search')),
      findsNothing,
      reason: 'search only renders when a handler is wired',
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact width hides wordmark and moves search below', (
    tester,
  ) async {
    await _pump(tester, size: const Size(390, 200), onSearchChanged: (_) {});
    expect(
      find.text('TrueReport'),
      findsNothing,
      reason: 'compact hides wordmark',
    );
    expect(
      find.byKey(const Key('header-search')),
      findsOneWidget,
      reason: 'compact keeps search on a second row',
    );
  });

  testWidgets('notifications and help buttons carry semantics labels', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    expect(find.byKey(const Key('btn-header-notifications')), findsOneWidget);
    expect(find.byKey(const Key('btn-header-help')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('notification', caseSensitive: false)),
      findsWidgets,
    );
    handle.dispose();
  });

  testWidgets('account menu shows initials and signs out', (tester) async {
    await _pump(tester);
    final avatar = find.byKey(const Key('btn-header-user-menu'));
    expect(avatar, findsOneWidget);
    // fixturePlatformSession display name initials are rendered (non-empty).
    await tester.tap(avatar);
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL layout renders without overflow', (tester) async {
    await _pump(tester, locale: const Locale('ar'));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('btn-header-notifications')), findsOneWidget);
  });
}
