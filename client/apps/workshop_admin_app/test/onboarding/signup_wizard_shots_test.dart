import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/features/onboarding/signup_wizard_page.dart';

import '../support/shot.dart';
import '../support/signup_fakes.dart';

Finder _field(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

/// The account step with realistic content: reached through the emailed-token
/// route so the shot covers the final step, not just the empty form.
Future<void> _pumpStep3(
  WidgetTester tester, {
  required Size size,
  Locale locale = const Locale('en'),
  String lang = 'en',
}) async {
  final fake = FakeSignupAuthController();
  await pumpShot(
    tester,
    size: size,
    locale: locale,
    bundled: true,
    overrides: signupOverrides(fake, lang: lang),
    child: const SignupWizardPage(initialToken: 'emailed-token'),
  );
  await tester.enterText(_field('signup-org'), 'Al Rashid Motors Group');
  await tester.enterText(_field('signup-branch'), 'Dubai - Al Quoz');
  await tester.enterText(_field('signup-owner'), 'Nora Al Mansoor');
  await tester.enterText(_field('signup-password'), 'Str0ngPassword!');
  await tester.enterText(_field('signup-confirm'), 'Str0ngPassword!');
  final terms = find.byKey(const Key('signup-terms'));
  await tester.ensureVisible(terms);
  await tester.pumpAndSettle();
  await tester.tap(terms);
  await tester.pumpAndSettle();
  // The form interactions scroll; the golden captures the page from the top.
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signup_step3_390', (tester) async {
    await _pumpStep3(tester, size: const Size(390, 844));
    await expectShot(tester, 'goldens/signup_step3_390.png');
  });

  testWidgets('signup_step3_390_rtl', (tester) async {
    await _pumpStep3(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      lang: 'ar',
    );
    await expectShot(tester, 'goldens/signup_step3_390_rtl.png');
  });

  testWidgets('signup_step3_1440', (tester) async {
    await _pumpStep3(tester, size: const Size(1440, 900));
    await expectShot(tester, 'goldens/signup_step3_1440.png');
  });
}
