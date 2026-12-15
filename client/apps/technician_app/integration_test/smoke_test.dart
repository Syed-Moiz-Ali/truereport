/// Smoke edge for the integration harness: the app boots against the real
/// local API and a technician signs in through the real form.
///
/// Run with tools/e2e/run_integration.ps1 (chromedriver + web-server), never
/// with `flutter test` - integration_test needs a device.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:technician_app/main.dart' as app;

const String _technicianEmail = String.fromEnvironment(
  'E2E_TECHNICIAN_EMAIL',
  defaultValue: 'tech.a@truereport.test',
);
const String _password = String.fromEnvironment('E2E_PASSWORD');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('technician signs in through the real form', (tester) async {
    expect(
      _password,
      isNotEmpty,
      reason: 'pass -E2EPassword or DEV_SEED_PASSWORD',
    );
    await app.main();
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('signin_email_field')),
      _technicianEmail,
    );
    await tester.enterText(
      find.byKey(const Key('signin_password_field')),
      _password,
    );
    await tester.tap(find.byKey(const Key('signin_primary_button')));
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 60),
    );

    // Signed in: the bay KPI strip is on screen.
    expect(find.byKey(const Key('bay-kpi-strip')), findsOneWidget);
  });
}
