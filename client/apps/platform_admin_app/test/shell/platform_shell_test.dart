import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/dashboard/dashboard_screen.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';
import 'package:platform_admin_app/src/ui/pt_shell.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

class _TestUiController extends UiMessageController {
  _TestUiController() : super(UiMessageClients.platformAdmin);

  @override
  UiMessageState build() => UiMessageState(
    activeLanguage: 'en',
    defaultLanguage: 'en',
    ready: true,
    manifest: fixtureUiManifest,
  );

  @override
  Future<bool> useLanguage(String languageCode) async {
    state = state.copyWith(activeLanguage: languageCode);
    return true;
  }
}

void main() {
  testWidgets('rail renders at 1024 and dock renders at 768 with no search field', (
    tester,
  ) async {
    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(1024, 768),
      child: const SizedBox.expand(),
    );
    expect(find.byKey(const Key('pt-shell-rail')), findsOneWidget);
    expect(find.byKey(const Key('pt-shell-dock')), findsNothing);
    expect(find.byKey(const Key('header-search')), findsNothing);
    expect(find.byIcon(Icons.search_rounded), findsNothing);

    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(768, 1024),
      child: const SizedBox.expand(),
    );
    expect(find.byKey(const Key('pt-shell-dock')), findsOneWidget);
    expect(find.byKey(const Key('pt-shell-rail')), findsNothing);
    expect(find.byKey(const Key('header-search')), findsNothing);
  });

  testWidgets('destination taps update route and reflect active selection', (
    tester,
  ) async {
    final navigated = <String>[];
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(),
      child: PtShell(
        currentRoute: '/workshops',
        onNavigate: navigated.add,
        child: const SizedBox.expand(),
      ),
    );

    expect(
      find.ancestor(
        of: find.byKey(const Key('nav-workshops')),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.selected == true,
        ),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('nav-dashboard')));
    await tester.tap(find.byKey(const Key('nav-checklist')));
    await tester.tap(find.byKey(const Key('nav-reports')));
    await tester.tap(find.byKey(const Key('nav-settings')));
    await tester.pumpAndSettle();

    expect(navigated, <String>[
      '/dashboard',
      '/checklist/items',
      '/reports/document-types',
      '/profile',
    ]);
  });

  testWidgets('account menu opens profile/languages/audit and confirms sign-out', (
    tester,
  ) async {
    final navigated = <String>[];
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(),
      child: PtShell(
        currentRoute: '/dashboard',
        onNavigate: navigated.add,
        child: const SizedBox.expand(),
      ),
    );

    // Profile
    await tester.tap(find.byKey(const Key('btn-header-user-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-menu-profile')));
    await tester.pumpAndSettle();

    // Languages
    await tester.tap(find.byKey(const Key('btn-header-user-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-menu-languages')));
    await tester.pumpAndSettle();

    // Audit log
    await tester.tap(find.byKey(const Key('btn-header-user-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-menu-audit')));
    await tester.pumpAndSettle();

    expect(navigated, <String>['/profile', '/profile/languages', '/audit-log']);

    // Sign out opens confirmation sheet first
    await tester.tap(find.byKey(const Key('btn-header-user-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-menu-signout')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('shell-signout-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('shell-signout-confirm')));
    await tester.pumpAndSettle();

    expect(navigated.last, '/signin');
  });

  testWidgets('language toggle switches active language', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        extra: [
          uiMessageControllerProvider.overrideWith(_TestUiController.new),
        ],
      ),
      child: const PtShell(
        currentRoute: '/dashboard',
        child: SizedBox.expand(),
      ),
    );

    expect(find.text('EN'), findsWidgets);
    await tester.tap(find.byKey(const Key('btn-header-language-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(find.text('AR'), findsWidgets);
  });

  testWidgets('content is not double-padded at 1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformScreenOverrides(),
      child: const DashboardScreen(),
    );

    final boxRect = tester.getRect(
      find.byKey(const Key('pt-shell-content-box')),
    );
    // Rail at 1440 is 264 px wide, so the content box spans 1440 - 264 = 1176 px
    // with zero shell horizontal padding.
    expect(boxRect.left, 264);
    expect(boxRect.width, 1176);
  });

  testWidgets('PtSurface and PtButton render cleanly', (tester) async {
    var tapped = false;
    await pumpShot(
      tester,
      child: Scaffold(
        body: PtSurface(
          child: PtButton(
            label: 'Action',
            onPressed: () => tapped = true,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Action'));
    expect(tapped, isTrue);
  });

  testWidgets('five rail labels are visible at 1024 and 1440, and bell/help open sheets', (
    tester,
  ) async {
    const expectedLabels = <String>[
      'Dashboard',
      'Workshops',
      'Checklist',
      'Reports',
      'Profile',
    ];
    for (final size in const <Size>[Size(1024, 768), Size(1440, 900)]) {
      await mountInShell(
        tester,
        route: '/dashboard',
        size: size,
        child: const SizedBox.expand(),
      );
      for (final label in expectedLabels) {
        expect(label, isNotEmpty);
        expect(
          find.descendant(
            of: find.byKey(const Key('pt-shell-rail')),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
    }

    // Bell opens notifications sheet
    await tester.tap(find.byKey(const Key('btn-header-notifications')));
    await tester.pumpAndSettle();
    expect(find.text('No notifications yet'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Help opens help sheet
    await tester.tap(find.byKey(const Key('btn-header-help')));
    await tester.pumpAndSettle();
    expect(find.text('Help & support'), findsOneWidget);
  });
}
