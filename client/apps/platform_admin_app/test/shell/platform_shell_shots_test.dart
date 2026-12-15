import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/auth/platform_login_page.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';
import 'package:platform_admin_app/src/ui/pt_tokens.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

Widget _sampleShellContent() {
  return Builder(
    builder: (context) {
      final type = context.ptType;
      return SingleChildScrollView(
        padding: context.ptGutterInsets.add(
          const EdgeInsets.symmetric(vertical: 24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Control Room', style: type.page),
            const SizedBox(height: 16),
            const PtSurface(
              header: PtSectionHeader(
                title: 'Platform overview',
                subtitle: 'Shell layout and navigation proof',
              ),
              trailing: PtPill(label: 'Healthy', tone: PtTone.success),
              child: Row(
                children: [
                  Expanded(
                    child: PtStat(label: 'Workshops', value: '12'),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: PtStat(label: 'Published', value: '97'),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

void main() {
  testWidgets('shell_390', (tester) async {
    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(390, 844),
      child: _sampleShellContent(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/shell_390.png');
  });

  testWidgets('shell_768', (tester) async {
    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(768, 1024),
      child: _sampleShellContent(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/shell_768.png');
  });

  testWidgets('shell_1024', (tester) async {
    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(1024, 768),
      child: _sampleShellContent(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/shell_1024.png');
  });

  testWidgets('shell_1440', (tester) async {
    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(1440, 900),
      child: _sampleShellContent(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/shell_1440.png');
  });

  testWidgets('shell_notifications_dialog_1440', (tester) async {
    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(1440, 900),
      child: _sampleShellContent(),
    );
    await tester.tap(find.byKey(const Key('btn-header-notifications')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/shell_notifications_dialog_1440.png');
  });

  testWidgets('shell_390_rtl', (tester) async {
    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(390, 844),
      locale: const Locale('ar'),
      child: _sampleShellContent(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/shell_390_rtl.png');
  });

  testWidgets('shell_390_200', (tester) async {
    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(390, 844),
      textScale: 2.0,
      child: _sampleShellContent(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/shell_390_200.png');
  });

  testWidgets('shell_1024_rtl', (tester) async {
    await mountInShell(
      tester,
      route: '/dashboard',
      size: const Size(1024, 768),
      locale: const Locale('ar'),
      child: _sampleShellContent(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/shell_1024_rtl.png');
  });

  testWidgets('signin_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: platformBaseOverrides(session: null),
      child: const PlatformLoginPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/signin_390.png');
  });

  testWidgets('signin_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(session: null),
      child: const PlatformLoginPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/signin_1440.png');
  });

  // L2-01: bundled-ARB locale goldens (real es/ar strings, not test maps).
  testWidgets('signin_390_es', (tester) async {
    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('es'),
      size: const Size(390, 844),
      overrides: platformBaseOverrides(
        session: null,
        bundledStrings: true,
        bundledLocale: 'es',
      ),
      child: const PlatformLoginPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/signin_390_es.png');
  });

  testWidgets('signin_390_ar', (tester) async {
    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('ar'),
      size: const Size(390, 844),
      overrides: platformBaseOverrides(
        session: null,
        bundledStrings: true,
        bundledLocale: 'ar',
      ),
      child: const PlatformLoginPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/signin_390_ar.png');
  });
}
