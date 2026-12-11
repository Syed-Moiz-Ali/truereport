import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/platform_router.dart';

import 'support/overrides.dart';

void main() {
  testWidgets('unknown route shows 404 with a way home', (tester) async {
    final container = ProviderContainer(overrides: platformBaseOverrides());
    addTearDown(container.dispose);
    final router = container.read(platformRouterProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromRemoteEnglish(const <String, String>{
            'button.back': 'Back to dashboard',
          }),
          child: MaterialApp.router(
            theme: platformTheme(),
            routerConfig: router,
          ),
        ),
      ),
    );
    router.go('/no-such-route-xyz');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('404'), findsOneWidget);
    expect(find.text('Back to dashboard'), findsOneWidget);
  });
}
