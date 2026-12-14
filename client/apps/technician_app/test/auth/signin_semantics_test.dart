/// FULLTEST S8 (automated semantics): the technician sign-in exposes
/// labelled text fields and a labelled submit/show-password button to
/// assistive technology, in both English and Arabic. Complements the
/// golden screenshots in signin_shots_test.dart (visual only).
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

Future<void> _pumpSignIn(WidgetTester tester, {required bool arabic}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final data = PreviewAuthData(arabic: arabic);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(() => FakeSignInController()),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(data.messages),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
          locale: Locale(arabic ? 'ar' : 'en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, child) => Directionality(
            textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const TechnicianSignInPage(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  testWidgets('english sign-in exposes labelled fields and buttons', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pumpSignIn(tester, arabic: false);

    expect(find.bySemanticsLabel('Sign in'), findsWidgets);
    // The show/hide toggle carries a REAL semantics label (S8 fix), not a
    // tooltip-only name.
    expect(
      tester.getSemantics(find.byKey(const Key('signin_reveal_toggle'))).label,
      contains('Show password'),
    );
    final textFields = find.byType(TextField);
    expect(
      textFields,
      findsWidgets,
      reason: 'email and password render as real text fields',
    );
    final announcements = <String>[];
    for (var i = 0; i < textFields.evaluate().length; i++) {
      final node = tester.getSemantics(textFields.at(i));
      expect(
        node.label.trim(),
        isNotEmpty,
        reason: 'each text field carries an assistive label',
      );
      announcements.add(node.label);
    }
    // S8: the caption comes FIRST, then the hint (was hint-only before).
    expect(announcements[0].trim().split('\n').first, 'Email');
    expect(announcements[0], contains('name@workshop.com'));
    expect(announcements[1].trim().split('\n').first, 'Password');
    expect(
      tester.getSemantics(find.bySemanticsLabel('Sign in').first).label,
      contains('Sign in'),
    );
    handle.dispose();
  });

  testWidgets('arabic sign-in exposes arabic semantics labels', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpSignIn(tester, arabic: true);

    expect(find.bySemanticsLabel('تسجيل الدخول'), findsWidgets);
    final fields = find.byType(TextField);
    final labels = [
      for (var i = 0; i < fields.evaluate().length; i++)
        tester.getSemantics(fields.at(i)).label,
    ];
    expect(labels[0].trim().split('\n').first, 'البريد الإلكتروني');
    expect(labels[1].trim().split('\n').first, 'كلمة المرور');
    handle.dispose();
  });
}
