/// M4-07: the technician sign-in wordmark follows the runtime brand when one
/// resolves, and keeps the bundled product title otherwise (pre-login there is
/// no organisation, so the default is the normal path).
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

const OrgBrand _brand = OrgBrand(brandName: 'Al Rashid Motors');

class _SeededBrandController extends OrgBrandController {
  _SeededBrandController(this._brand);

  final OrgBrand _brand;

  @override
  OrgBrand? build() => _brand;
}

Future<void> _pumpSignIn(WidgetTester tester, {OrgBrand? brand}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  const data = PreviewAuthData(arabic: false);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(() => FakeSignInController()),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
        if (brand != null)
          orgBrandProvider.overrideWith(() => _SeededBrandController(brand)),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(data.messages),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
          locale: const Locale('en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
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
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  testWidgets('unbranded sign-in keeps the bundled product title', (
    tester,
  ) async {
    await _pumpSignIn(tester);
    expect(find.text('TrueReport'), findsWidgets);
  });

  testWidgets('branded sign-in shows the organisation wordmark', (
    tester,
  ) async {
    await _pumpSignIn(tester, brand: _brand);
    expect(find.text('Al Rashid Motors'), findsWidgets);
    expect(find.text('TrueReport'), findsNothing);
  });
}
