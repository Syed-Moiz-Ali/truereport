/// DEC-02: management-controlled technician assignment.
///
/// The technician never selects organisation/branch (server-refused), and a
/// missing or ambiguous assignment is a blocked state with clear copy - never a
/// silent fallback to another membership.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/auth/signin/technician_sign_in_page.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/auth_sample.dart';

Future<void> _pumpBlocked(WidgetTester tester, String failureCode) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  const data = PreviewAuthData(arabic: false);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(
          () => FakeSignInController(failureCode: failureCode),
        ),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(data.messages),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
          locale: const Locale('en'),
          supportedLocales: const <Locale>[Locale('en')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: const TechnicianSignInPage(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.enterText(
    find.byKey(const Key('signin_email_field')),
    'tech@workshop.test',
  );
  await tester.enterText(
    find.byKey(const Key('signin_password_field')),
    'Password1!',
  );
  await tester.tap(find.byKey(const Key('signin_primary_button')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  testWidgets('missing assignment renders the blocked workshop-access copy', (
    tester,
  ) async {
    await _pumpBlocked(tester, 'TECHNICIAN_ASSIGNMENT_MISSING');
    expect(
      find.text('Workshop access only. Contact your admin for access.'),
      findsWidgets,
    );
  });

  testWidgets('ambiguous assignment renders the blocked workshop-access copy', (
    tester,
  ) async {
    await _pumpBlocked(tester, 'TECHNICIAN_ASSIGNMENT_CONFLICT');
    expect(
      find.text('Workshop access only. Contact your admin for access.'),
      findsWidgets,
    );
  });

  testWidgets('a managed-assignment refusal names the workshop admin', (
    tester,
  ) async {
    await _pumpBlocked(tester, 'TECHNICIAN_MANAGED_ASSIGNMENT');
    expect(find.text('Contact your workshop admin.'), findsOneWidget);
  });
}
