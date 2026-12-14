/// FULLTEST S8 (automated semantics): the workshop sign-in exposes
/// labelled email/password fields and a labelled submit button to
/// assistive technology.
library;

import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/features/auth/workshop_login_page.dart';

import 'support/shot.dart';

class _SignedOut extends AuthController {
  @override
  Future<Session?> build() async => null;
}

void main() {
  testWidgets('sign-in exposes labelled fields and submit button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpShot(
      tester,
      overrides: [authControllerProvider.overrideWith(_SignedOut.new)],
      messages: const <String, String>{
        'emailLabel': 'Email',
        'passwordLabel': 'Password',
        'signInButton': 'Sign in',
        'signingIn': 'Signing in…',
        'signinEmailHint': 'name@workshop.com',
        'signinPasswordHint': 'Enter your password',
        'requiredField': 'This field is required.',
        'invalidEmail': 'Enter a valid email address.',
        'invalidCredentials': 'Email or password is incorrect.',
        'networkError': 'Cannot reach the server.',
        'genericError': 'Something went wrong.',
        'signinCheckFields': 'Check the fields and try again.',
        'signInTitle': 'Workshop sign in',
        'signInSubtitle': 'Sign in with your workshop account.',
        'signInPortalLabel': 'Workshop',
        'signInHelp': 'Contact your admin for access.',
        'twoFactorLabel': 'Verification code',
        'twoFactorRequired': 'Enter the 6-digit code.',
      },
      child: const WorkshopLoginPage(),
    );
    expect(tester.takeException(), isNull);

    expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
    expect(find.byKey(const Key('sign-in-password')), findsOneWidget);
    expect(find.byKey(const Key('sign-in-submit')), findsOneWidget);

    final textFields = find.byType(TextField);
    expect(
      textFields,
      findsWidgets,
      reason: 'email and password render as real text fields',
    );
    for (var i = 0; i < textFields.evaluate().length; i++) {
      final node = tester.getSemantics(textFields.at(i));
      expect(
        node.label.trim(),
        isNotEmpty,
        reason: 'each text field carries an assistive label',
      );
    }
    final submitNode = tester.getSemantics(
      find.byKey(const Key('sign-in-submit')),
    );
    expect(
      submitNode.label.trim(),
      isNotEmpty,
      reason: 'the submit button carries an assistive label',
    );
    handle.dispose();
  });
}
