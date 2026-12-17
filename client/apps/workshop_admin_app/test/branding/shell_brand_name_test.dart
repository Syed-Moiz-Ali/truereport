import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/ui/ws_shell.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

/// The shell wordmark is the runtime organisation brand when one applies and
/// the TrueReport platform default otherwise (M4-07 sweep, E-01).
void main() {
  Future<void> pumpShell(WidgetTester tester, {String? brandName}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: wsTheme(),
        home: WsShell(
          workshopName: 'Downtown Branch',
          brandName: brandName ?? platformBrandName,
          selectedIndex: 0,
          onSelected: (_) {},
          destinations: const <WsShellDestination>[
            WsShellDestination(
              label: 'Overview',
              icon: Icons.dashboard_outlined,
              selectedIcon: Icons.dashboard,
              key: Key('shell-destination'),
            ),
          ],
          accountInitials: 'AB',
          accountName: 'Aminah Badr',
          accountEmail: 'aminah@example.test',
          onSettings: () {},
          onSignOut: () {},
          onToggleLanguage: () {},
          languageLabel: 'English',
          settingsLabel: 'Settings',
          signOutLabel: 'Sign out',
          navigationLabel: 'Navigation',
          child: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('unbranded shell shows the platform default wordmark', (
    tester,
  ) async {
    await pumpShell(tester);
    expect(find.text('TrueReport'), findsWidgets);
  });

  testWidgets('branded shell shows the organisation wordmark', (tester) async {
    await pumpShell(tester, brandName: 'Al Rashid Motors');
    expect(find.text('Al Rashid Motors'), findsWidgets);
    expect(find.text('TrueReport'), findsNothing);
  });
}
