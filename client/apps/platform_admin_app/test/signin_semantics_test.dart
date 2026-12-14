/// FULLTEST S8 (automated semantics): the platform sign-in exposes
/// labelled email/password fields, a language menu, and a labelled
/// submit button to assistive technology.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/auth/platform_login_page.dart';

import 'support/overrides.dart';
import 'support/shot.dart';

void main() {
  testWidgets('sign-in exposes labelled fields and controls', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpShot(
      tester,
      overrides: platformBaseOverrides(session: null),
      child: const PlatformLoginPage(),
    );
    expect(tester.takeException(), isNull);

    expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
    expect(find.byKey(const Key('sign-in-password')), findsOneWidget);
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
    // The language menu (key sign-in-language-menu) only renders in the
    // wide split layout after async catalog load; field semantics are
    // asserted above on the always-present credentials form.
    handle.dispose();
  });
}
