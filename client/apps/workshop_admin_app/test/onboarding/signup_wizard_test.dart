import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:workshop_admin_app/src/features/auth/workshop_login_page.dart';
import 'package:workshop_admin_app/src/features/onboarding/signup_wizard_page.dart';

import '../support/shot.dart';
import '../support/signup_fakes.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeSignupAuthController fake, {
  Size size = const Size(390, 844),
  Locale locale = const Locale('en'),
  String lang = 'en',
  String? initialToken,
  GoRouter? router,
}) {
  return pumpShot(
    tester,
    size: size,
    locale: locale,
    bundled: true,
    overrides: signupOverrides(fake, lang: lang),
    child: router == null
        ? SignupWizardPage(initialToken: initialToken)
        : Router(
            routerDelegate: router.routerDelegate,
            routeInformationProvider: router.routeInformationProvider,
            routeInformationParser: router.routeInformationParser,
          ),
  );
}

Finder _field(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

/// The step-3 submit sits below the phone fold; bring it into the viewport
/// before tapping (a tap on an off-screen widget never hits).
Future<void> _tapSubmit(WidgetTester tester) async {
  final submit = find.byKey(const Key('signup-submit'));
  await tester.ensureVisible(submit);
  await tester.pumpAndSettle();
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

Future<void> _fillCompleteForm(
  WidgetTester tester, {
  String password = 'Str0ngPassword!',
  String confirm = 'Str0ngPassword!',
  bool terms = true,
}) async {
  await tester.enterText(_field('signup-org'), 'Workshop Group');
  await tester.enterText(_field('signup-branch'), 'Dubai');
  await tester.enterText(_field('signup-owner'), 'Nora Owner');
  await tester.enterText(_field('signup-password'), password);
  await tester.enterText(_field('signup-confirm'), confirm);
  if (terms) {
    final termsFinder = find.byKey(const Key('signup-terms'));
    await tester.ensureVisible(termsFinder);
    await tester.pumpAndSettle();
    await tester.tap(termsFinder);
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sign-in entry opens the signup route', (tester) async {
    final fake = FakeSignupAuthController();
    final router = GoRouter(
      initialLocation: '/signin',
      routes: [
        GoRoute(
          path: '/signin',
          builder: (context, state) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('open-signup'),
                onPressed: () => context.go('/signup'),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/signup',
          builder: (context, state) => const SignupWizardPage(),
        ),
      ],
    );
    await _pump(tester, fake, router: router);

    await tester.tap(find.byKey(const Key('open-signup')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('signup-email')), findsOneWidget);
  });

  testWidgets('sign-in page shows the signup entry and opens the wizard', (
    tester,
  ) async {
    final fake = FakeSignupAuthController();
    final router = GoRouter(
      initialLocation: '/signin',
      routes: [
        GoRoute(
          path: '/signin',
          builder: (context, state) => const WorkshopLoginPage(),
        ),
        GoRoute(
          path: '/signup',
          builder: (context, state) => const SignupWizardPage(),
        ),
      ],
    );
    await _pump(tester, fake, router: router);

    expect(find.byKey(const Key('sign-in-signup')), findsOneWidget);
    final entry = find.byKey(const Key('sign-in-signup'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('signup-email')), findsOneWidget);
  });

  testWidgets('step 1 rejects an invalid email without a request', (
    tester,
  ) async {
    final fake = FakeSignupAuthController();
    await _pump(tester, fake);

    await tester.enterText(_field('signup-email'), 'not-an-email');
    await tester.tap(find.byKey(const Key('signup-submit')));
    await tester.pumpAndSettle();

    expect(fake.requests, isEmpty);
    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('en')).invalidEmail,
      ),
      findsOneWidget,
    );
  });

  testWidgets('step 1 posts the email and advances to verify', (tester) async {
    final fake = FakeSignupAuthController();
    await _pump(tester, fake);

    await tester.enterText(_field('signup-email'), ' owner@workshop.test ');
    await tester.tap(find.byKey(const Key('signup-submit')));
    await tester.pumpAndSettle();

    expect(fake.requests.single['step'], 'request');
    expect(fake.requests.single['email'], 'owner@workshop.test');
    expect(fake.requests.single['captchaToken'], isNull);
    expect(find.byKey(const Key('signup-token')), findsOneWidget);
    // Neutral 202 message: no account existence hint, just "Delivery sent".
    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('en')).deliverySent,
      ),
      findsWidgets,
    );
  });

  testWidgets('captcha slot is hidden by default', (tester) async {
    final fake = FakeSignupAuthController();
    await _pump(tester, fake);

    expect(find.byKey(const Key('signup-captcha')), findsNothing);
  });

  testWidgets('captcha slot renders and its token is sent when enabled', (
    tester,
  ) async {
    final fake = FakeSignupAuthController();
    await pumpShot(
      tester,
      size: const Size(390, 844),
      bundled: true,
      overrides: <Override>[
        ...signupOverrides(fake),
        signupCaptchaBuilderProvider.overrideWithValue(
          (onToken) => TextButton(
            key: const Key('fake-captcha'),
            onPressed: () => onToken('captcha-token'),
            child: const Text('captcha'),
          ),
        ),
      ],
      child: const SignupWizardPage(),
    );

    expect(find.byKey(const Key('signup-captcha')), findsOneWidget);
    await tester.tap(find.byKey(const Key('fake-captcha')));
    await tester.enterText(_field('signup-email'), 'owner@workshop.test');
    await tester.tap(find.byKey(const Key('signup-submit')));
    await tester.pumpAndSettle();

    expect(fake.requests.single['captchaToken'], 'captcha-token');
  });

  testWidgets('verify success opens the account step', (tester) async {
    final fake = FakeSignupAuthController();
    await _pump(tester, fake, initialToken: 'emailed-token');

    expect(fake.requests.single['step'], 'verify');
    expect(fake.requests.single['token'], 'emailed-token');
    expect(find.byKey(const Key('signup-org')), findsOneWidget);
  });

  testWidgets('expired token shows the verify error with a retry action', (
    tester,
  ) async {
    final fake = FakeSignupAuthController()
      ..verifyError = const AppFailure(
        code: 'SIGNUP_TOKEN_INVALID',
        messageKey: 'error.signup.invalid',
        statusCode: 400,
      );
    await _pump(tester, fake, initialToken: 'expired-token');

    final en = lookupWorkshopAdminLocalizations(const Locale('en'));
    expect(find.text(en.couldNotVerify), findsOneWidget);
    expect(find.text(en.retry), findsOneWidget);
    expect(find.byKey(const Key('signup-org')), findsNothing);
  });

  testWidgets('used token shows the verify error with a retry action', (
    tester,
  ) async {
    final fake = FakeSignupAuthController()
      ..verifyError = const AppFailure(
        code: 'SIGNUP_TOKEN_USED',
        messageKey: 'error.signup.used',
        statusCode: 400,
      );
    await _pump(tester, fake, initialToken: 'used-token');

    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('en')).couldNotVerify,
      ),
      findsOneWidget,
    );
  });

  testWidgets('retry after an expired token restarts at the email step', (
    tester,
  ) async {
    final fake = FakeSignupAuthController()
      ..verifyError = const AppFailure(
        code: 'SIGNUP_TOKEN_INVALID',
        messageKey: 'error.signup.invalid',
        statusCode: 400,
      );
    await _pump(tester, fake, initialToken: 'expired-token');

    await tester.tap(
      find.text(lookupWorkshopAdminLocalizations(const Locale('en')).retry),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('signup-email')), findsOneWidget);
  });

  testWidgets('network failure on request shows the offline message', (
    tester,
  ) async {
    final fake = FakeSignupAuthController()
      ..requestError = const AppFailure(
        code: 'CONNECTIONERROR',
        messageKey: 'error.network',
      );
    await _pump(tester, fake);

    await tester.enterText(_field('signup-email'), 'owner@workshop.test');
    await tester.tap(find.byKey(const Key('signup-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('en')).networkError,
      ),
      findsOneWidget,
    );
    // Nothing is queued offline: the wizard stays on step 1.
    expect(find.byKey(const Key('signup-token')), findsNothing);
  });

  testWidgets(
    'account step validates password policy, match and required fields',
    (tester) async {
      final fake = FakeSignupAuthController();
      await _pump(tester, fake, initialToken: 'emailed-token');

      await _tapSubmit(tester);
      await tester.pumpAndSettle();

      final en = lookupWorkshopAdminLocalizations(const Locale('en'));
      expect(find.text(en.requiredField), findsWidgets);

      await _fillCompleteForm(tester, password: 'short', confirm: 'short');
      await _tapSubmit(tester);
      await tester.pumpAndSettle();
      expect(find.text(en.passwordPolicy), findsWidgets);

      await tester.enterText(_field('signup-password'), 'Str0ngPassword!');
      await tester.enterText(_field('signup-confirm'), 'Different0ne!');
      await _tapSubmit(tester);
      await tester.pumpAndSettle();
      expect(find.text(en.passwordMismatch), findsOneWidget);

      expect(
        fake.requests.where((request) => request['step'] == 'complete'),
        isEmpty,
      );
    },
  );

  testWidgets('account step requires the terms checkbox', (tester) async {
    final fake = FakeSignupAuthController();
    await _pump(tester, fake, initialToken: 'emailed-token');
    await _fillCompleteForm(tester, terms: false);

    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('en')).termsRequired,
      ),
      findsOneWidget,
    );
    expect(
      fake.requests.where((request) => request['step'] == 'complete'),
      isEmpty,
    );
  });

  testWidgets('409 after verify shows the registered-email message', (
    tester,
  ) async {
    final fake = FakeSignupAuthController()
      ..completeError = const AppFailure(
        code: 'USER_EMAIL_EXISTS',
        messageKey: 'error.email.exists',
        statusCode: 409,
      );
    await _pump(tester, fake, initialToken: 'emailed-token');
    await _fillCompleteForm(tester);

    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('en')).emailAlreadyInUse,
      ),
      findsOneWidget,
    );
  });

  testWidgets('complete posts the form and navigates signed in', (
    tester,
  ) async {
    final fake = FakeSignupAuthController();
    final router = GoRouter(
      initialLocation: '/signup/verify?token=emailed-token',
      routes: [
        GoRoute(
          path: '/signup',
          builder: (context, state) => const SignupWizardPage(),
          routes: [
            GoRoute(
              path: 'verify',
              builder: (context, state) => SignupWizardPage(
                initialToken: state.uri.queryParameters['token'],
              ),
            ),
          ],
        ),
        GoRoute(
          path: '/workshop',
          builder: (context, state) =>
              const Scaffold(body: Text('signed-in-home')),
        ),
      ],
    );
    await _pump(tester, fake, router: router);
    await _fillCompleteForm(tester);

    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    final complete = fake.requests.last;
    expect(complete['step'], 'complete');
    expect(complete['completionToken'], 'completion-1');
    expect(complete['orgName'], 'Workshop Group');
    expect(complete['branchName'], 'Dubai');
    expect(complete['ownerName'], 'Nora Owner');
    expect(find.text('signed-in-home'), findsOneWidget);
  });
}
