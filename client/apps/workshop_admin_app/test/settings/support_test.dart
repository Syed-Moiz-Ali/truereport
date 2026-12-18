import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/settings/support/support_config.dart';
import 'package:workshop_admin_app/src/features/settings/support/support_diagnostics.dart';
import 'package:workshop_admin_app/src/features/settings/support/support_settings_card.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

import '../support/overrides.dart';

const Map<String, String> _en = <String, String>{
  'platformHelpTitle': 'Help & support',
  'platformHelpBody': 'Contact platform support or read the admin guide.',
  'platformHelpDocs': 'Open admin guide',
  'templatesVersionTitle': 'Version {version}',
  'settingsLanguage': 'Language',
  'settingsWorkshop': 'Workshop',
  'wsBranch': 'Branch',
  'copy': 'Copy',
  'copied': 'Copied to clipboard',
};

/// Org + branch session: the diagnostics must name both active scopes.
Session _session() => const Session(
  accessToken: 'test-token',
  refreshToken: 'test-refresh',
  user: User(
    id: 'u-1',
    email: 'nora.almansoor@alrashidmotors.ae',
    displayName: 'Nora Al Mansoor',
    platformAdmin: false,
    totpEnabled: false,
  ),
  memberships: <Membership>[
    Membership(
      workshopId: 'ws-1',
      workshopName: 'Al Rashid Motors - Dubai',
      role: Role.workshopAdmin,
    ),
  ],
  organisations: <OrganisationMembership>[
    OrganisationMembership(
      id: 'org-1',
      name: 'Al Rashid Motors Group',
      role: Role.orgOwner,
    ),
  ],
  activeOrganisationId: 'org-1',
  activeWorkshopId: 'ws-1',
);

Future<void> _pumpCard(
  WidgetTester tester, {
  Size size = const Size(900, 900),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: workshopOverrides(session: _session()),
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_en),
        child: MaterialApp(
          theme: wsTheme(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(textScale),
            ),
            child: const Scaffold(
              body: SingleChildScrollView(child: SupportSettingsCard()),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final t = UiStrings.fromMessages(_en);

  test('diagnostics carry the build, locale and active tenant only', () {
    final text = supportDiagnosticsText(
      t: t,
      locale: 'en-AE',
      organisationName: 'Al Rashid Motors Group',
      branchName: 'Al Rashid Motors - Dubai',
    );

    expect(text, contains('Version $appVersion'));
    expect(text, contains('Language: en-AE'));
    expect(text, contains('Al Rashid Motors Group'));
    expect(text, contains('Al Rashid Motors - Dubai'));
    // No credentials, no user identity, no stray PII.
    expect(text, isNot(contains('@')));
    expect(text, isNot(contains('test-token')));
    expect(text, isNot(contains('test-refresh')));
    expect(text, isNot(contains('Nora')));
  });

  test('diagnostics omit empty tenant scopes', () {
    final text = supportDiagnosticsText(
      t: t,
      locale: 'ar',
      organisationName: '  ',
      branchName: '',
    );

    expect(text, contains('Version $appVersion'));
    expect(text, contains('Language: ar'));
    expect(text, isNot(contains('Workshop')));
    expect(text, isNot(contains('Branch')));
    expect(text.split('\n'), hasLength(2));
  });

  test('mailto URI points at the configured mailbox', () {
    final uri = supportMailtoUri();
    expect(uri.scheme, 'mailto');
    expect(uri.path, supportEmail);
    expect(uri.toString(), 'mailto:$supportEmail');
  });

  testWidgets('card lists the contact details and copies safe diagnostics', (
    tester,
  ) async {
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await _pumpCard(tester);

    expect(find.byKey(const Key('settings-support-card')), findsOneWidget);
    expect(find.text('Help & support'), findsOneWidget);
    expect(find.textContaining('support@your-domain.com'), findsOneWidget);
    expect(find.textContaining('your-domain.com/help.html'), findsOneWidget);
    expect(find.text('Version $appVersion'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-support-copy')));
    await tester.pumpAndSettle();

    expect(copied, isNotNull);
    expect(copied, contains('Version $appVersion'));
    expect(copied, contains('Language: en'));
    expect(copied, contains('Al Rashid Motors Group'));
    expect(copied, contains('Al Rashid Motors - Dubai'));
    expect(copied, isNot(contains('test-token')));
    expect(copied, isNot(contains('test-refresh')));
    expect(copied, isNot(contains('Nora')));
    expect(find.text('Copied to clipboard'), findsOneWidget);
  });

  testWidgets('tapping the mailbox copies it off web (no launcher in tests)', (
    tester,
  ) async {
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await _pumpCard(tester);
    await tester.tap(find.byKey(const Key('settings-support-email')));
    await tester.pumpAndSettle();

    expect(copied, supportEmail);
  });

  testWidgets('card survives a phone width at 200% text scale', (tester) async {
    await _pumpCard(tester, size: const Size(390, 844), textScale: 2.0);

    expect(find.byKey(const Key('settings-support-card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
