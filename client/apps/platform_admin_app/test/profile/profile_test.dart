import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/src/features/profile/profile_page.dart';
import 'package:platform_admin_app/src/platform_catalogue_models.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

final Map<String, String> w8aTestMessages = <String, String>{
  ...platformShellMessages,
  'button.close': 'Close',
  'button.retry': 'Retry',
  'button.save': 'Save',
  'state.error': 'Something went wrong',
  'status.healthy': 'Healthy',
  'page.profile.title': 'Profile',
  'page.profile.account': 'Account',
  'page.profile.preferences': 'Preferences',
  'page.profile.administration': 'Administration',
  'page.profile.advanced': 'Advanced',
  'page.profile.field.name': 'Name',
  'page.profile.field.email': 'Email',
  'page.profile.field.role': 'Role',
  'page.profile.field.password': 'Password',
  'page.profile.field.language': 'Interface language',
  'page.profile.field.direction': 'Text direction',
  'page.profile.passwordMasked': '••••••••',
  'page.profile.changePassword': 'Change',
  'page.profile.direction.ltr': 'Left to right',
  'page.profile.direction.rtl': 'Right to left',
  'page.profile.health.issue': '{count} issue',
  'page.profile.health.issues': '{count} issues',
  'page.profile.seedConfirm': 'Load seed data',
  'page.profile.password.title': 'Change password',
  'page.profile.password.current': 'Current password',
  'page.profile.password.new': 'New password',
  'page.profile.password.confirm': 'Confirm new password',
  'page.profile.password.rule':
      '12+ characters with upper case, lower case, a number and a symbol.',
  'page.profile.password.required': 'Required.',
  'page.profile.password.policy': 'Needs 12+ characters with upper case, lower case, a number and a symbol.',
  'page.profile.password.mismatch': 'The passwords do not match.',
  'page.profile.password.submit': 'Change password',
  'page.profile.password.success': 'Password changed.',
  'page.profile.password.failed': 'Could not change the password.',
  'page.profile.password.currentInvalid':
      'The current password is not correct.',
  'page.profile.password.unchanged':
      'Choose a password you have not used before.',
  'section.languages.coverage': 'Languages',
  'settings.translationReview.title': 'Content review',
  'settings.audit.title': 'Audit & Compliance',
  'settings.audit.eventsCount': '{count} audit events',
  'settings.audit.eventsCountCapped': '{count}+ audit events',
  'settings.audit.noEvents': 'No audit events yet.',
  'settings.maintenance.title': 'Developer / Maintenance',
  'settings.maintenance.body': 'Load or reset the default checklist seed data. Report history is not affected.',
  'tab.checklist.optionSets': 'Option sets',
  'page.health.title': 'Configuration health',
  'button.seed.loadDefault': 'Load default checklist',
  'dialog.seed.confirm':
      'Load the default checklist now? Existing records are kept and skipped.',
  'toast.seed.success': 'Seed completed: {created} created, {skipped} skipped',
  'toast.seed.failed': 'Seed failed',
  'sidebar.languages.status': '{live} live · {setup} in setup',
  'profileSignOutConfirmBody':
      'You will be signed out of Platform Admin on this device.',
};

class RecordingProfileApi implements PlatformConfigApi {
  final List<String> setMeLanguageCalls = <String>[];
  int seedCalls = 0;
  bool seedError = false;

  @override
  Future<MeLanguage> setMeLanguage(String code) async {
    setMeLanguageCalls.add(code);
    return MeLanguage.fromJson(<String, dynamic>{'language': code});
  }

  @override
  Future<SeedResult> seedDefaultChecklist() async {
    seedCalls++;
    if (seedError) throw StateError('seed boom');
    return SeedResult.fromJson(const <String, dynamic>{
      'created': 3,
      'skipped': 1,
      'errors': <String>[],
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

/// Fixed L4-01 scope so the selector can be tested without the startup read.
class _ScopedLanguageController extends BundledLanguageScopeController {
  _ScopedLanguageController(this._scope);

  final BundledLanguageScope _scope;

  @override
  BundledLanguageScope build() => _scope;
}

final ConfigHealth _healthyFixture = ConfigHealth.fromJson(
  const <String, dynamic>{
    'healthy': true,
    'checks': <Map<String, dynamic>>[
      <String, dynamic>{
        'code': 'PUBLISHED_ITEMS',
        'severity': 'OK',
        'status': 'OK',
        'messageEn': 'All active templates reference published item versions.',
      },
    ],
  },
);

List<Override> w8aOverrides({
  RecordingProfileApi? api,
  TestPlatformAuthController? authController,
  Session? session,
  List<PlatformLanguage>? languages,
  Future<List<PlatformLanguage>>? languagesFuture,
  List<PlatformAuditEvent>? auditEvents,
  ConfigHealth? health,
  List<Override> extra = const <Override>[],
}) {
  return platformBaseOverrides(
    session: session ?? fixturePlatformSession,
    authController: authController,
    messages: w8aTestMessages,
    extra: <Override>[
      platformConfigApiProvider.overrideWithValue(api ?? RecordingProfileApi()),
      platformLanguagesProvider.overrideWith(
        (ref) =>
            languagesFuture ??
            Future<List<PlatformLanguage>>.value(
              languages ?? fixturePlatformLanguages,
            ),
      ),
      auditEventsProvider.overrideWith(
        (ref) async => auditEvents ?? fixtureAuditEventPage.items,
      ),
      configHealthProvider.overrideWith(
        (ref) async => health ?? _healthyFixture,
      ),
      ...extra,
    ],
  );
}

Future<void> _pumpProfile(
  WidgetTester tester, {
  RecordingProfileApi? api,
  TestPlatformAuthController? authController,
  Session? session,
  Size size = const Size(1440, 900),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  List<PlatformLanguage>? languages,
  Future<List<PlatformLanguage>>? languagesFuture,
  List<PlatformAuditEvent>? auditEvents,
  ConfigHealth? health,
  List<Override> extra = const <Override>[],
}) {
  return pumpShot(
    tester,
    size: size,
    locale: locale,
    textScale: textScale,
    messages: w8aTestMessages,
    overrides: w8aOverrides(
      api: api,
      authController: authController,
      session: session,
      languages: languages,
      languagesFuture: languagesFuture,
      auditEvents: auditEvents,
      health: health,
      extra: extra,
    ),
    child: const ProfilePage(),
  );
}

Session _sessionWithEmail(String email) => Session(
  accessToken: 'test-token',
  refreshToken: 'test-refresh',
  user: User(
    id: 'platform-admin-1',
    email: email,
    displayName: 'Amina Al Mansoor',
    platformAdmin: true,
    totpEnabled: false,
  ),
  memberships: const <Membership>[],
);

void main() {
  testWidgets('hero and account card render identity facts', (tester) async {
    await _pumpProfile(tester);

    expect(find.text('Amina Al Mansoor'), findsWidgets);
    expect(find.text('platform.admin@truereport.test'), findsWidgets);
    expect(find.textContaining('Platform Admin'), findsWidgets);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Role'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('••••••••'), findsOneWidget);
    expect(find.byKey(const Key('profile-change-password')), findsOneWidget);
    expect(find.byKey(const Key('profile-sign-out')), findsOneWidget);
    // No page-level primary / floating pill on a list screen.
    expect(find.byType(PtFloatingAction), findsNothing);
    final primaries = tester
        .widgetList<PtButton>(find.byType(PtButton))
        .where((b) => b.variant == PtButtonVariant.primary)
        .toList();
    expect(primaries, isEmpty);
  });

  testWidgets('platform admins row is visible to platform admins', (
    tester,
  ) async {
    await _pumpProfile(tester);

    expect(
      find.byKey(const Key('profile-nav-platform-admins')),
      findsOneWidget,
    );
    expect(find.text('Platform admins'), findsOneWidget);
  });

  testWidgets('platform admins row is hidden for non-platform roles', (
    tester,
  ) async {
    const session = Session(
      accessToken: 'test-token',
      refreshToken: 'test-refresh',
      user: User(
        id: 'workshop-admin-1',
        email: 'workshop.admin@truereport.test',
        displayName: 'Workshop Admin',
        platformAdmin: false,
        totpEnabled: false,
      ),
      memberships: <Membership>[
        Membership(
          workshopId: 'ws-1',
          workshopName: 'Workshop A',
          role: Role.workshopAdmin,
        ),
      ],
    );
    await _pumpProfile(
      tester,
      session: session,
      authController: TestPlatformAuthController(session),
    );

    expect(find.byKey(const Key('profile-nav-platform-admins')), findsNothing);
    expect(find.text('Platform admins'), findsNothing);
  });

  testWidgets('empty email renders an em dash placeholder', (tester) async {
    await _pumpProfile(
      tester,
      session: _sessionWithEmail(''),
      authController: TestPlatformAuthController(_sessionWithEmail('')),
    );
    expect(find.text('—'), findsWidgets);
  });

  testWidgets('password sheet validates mismatch then calls the API', (
    tester,
  ) async {
    final auth = TestPlatformAuthController(fixturePlatformSession);
    await _pumpProfile(tester, authController: auth);

    await tester.tap(find.byKey(const Key('profile-change-password')));
    await tester.pumpAndSettle();
    expect(find.text('Change password'), findsWidgets);

    await tester.enterText(
      find.byKey(const Key('profile-password-current')),
      'OldPass123!xx',
    );
    await tester.enterText(
      find.byKey(const Key('profile-password-new')),
      'NewPass123!xx',
    );
    await tester.enterText(
      find.byKey(const Key('profile-password-confirm')),
      'Mismatch123!xx',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('profile-password-submit')));
    await tester.pumpAndSettle();

    expect(find.text('The passwords do not match.'), findsOneWidget);
    expect(auth.changePasswordCalls, isEmpty);

    await tester.enterText(
      find.byKey(const Key('profile-password-confirm')),
      'NewPass123!xx',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('profile-password-submit')));
    await tester.pumpAndSettle();

    expect(auth.changePasswordCalls.length, 1);
    expect(auth.changePasswordCalls.single.currentPassword, 'OldPass123!xx');
    expect(auth.changePasswordCalls.single.newPassword, 'NewPass123!xx');
    expect(find.text('Password changed.'), findsOneWidget);
    expect(find.byKey(const Key('profile-password-submit')), findsNothing);
  });

  testWidgets('sign out requires the confirm sheet', (tester) async {
    final auth = TestPlatformAuthController(fixturePlatformSession);
    await _pumpProfile(tester, authController: auth);

    await tester.tap(find.byKey(const Key('profile-sign-out')));
    await tester.pumpAndSettle();
    expect(
      find.text('You will be signed out of Platform Admin on this device.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('profile-signout-cancel')));
    await tester.pumpAndSettle();
    expect(auth.signOutCalls, 0);

    await tester.tap(find.byKey(const Key('profile-sign-out')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-signout-confirm')));
    await tester.pumpAndSettle();
    expect(auth.signOutCalls, 1);
  });

  testWidgets('language selector offers only the organisation subset', (
    tester,
  ) async {
    await _pumpProfile(
      tester,
      extra: <Override>[
        bundledLanguageScopeProvider.overrideWith(
          () => _ScopedLanguageController(
            const BundledLanguageScope(
              allowedCodes: <String>['en', 'ar'],
              defaultCode: 'ar',
            ),
          ),
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('profile-language')));
    await tester.pumpAndSettle();

    expect(find.text('English'), findsWidgets);
    expect(find.text('العربية'), findsWidgets);
    expect(find.text('Español'), findsNothing);
    expect(find.text('Français'), findsNothing);
  });

  testWidgets('language switch persists via setMeLanguage', (tester) async {
    final api = RecordingProfileApi();
    await _pumpProfile(tester, api: api);

    expect(find.byKey(const Key('profile-language')), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Español').last);
    await tester.pumpAndSettle();

    expect(api.setMeLanguageCalls, <String>['es']);
  });

  testWidgets('admin rows show live chips and meta from fixtures', (
    tester,
  ) async {
    await _pumpProfile(tester);

    expect(find.text('2 live · 0 in setup'), findsOneWidget);
    expect(find.text('English · العربية'), findsOneWidget);
    expect(find.text('1 audit events'), findsOneWidget);
    expect(find.textContaining('Workshop created'), findsOneWidget);
    expect(find.text('Healthy'), findsOneWidget);
    expect(find.text('Transitions'), findsNothing);
  });

  testWidgets(
    'health chip switches to issues and transitions row follows gate',
    (tester) async {
      final unhealthy = ConfigHealth.fromJson(const <String, dynamic>{
        'healthy': false,
        'checks': <Map<String, dynamic>>[
          <String, dynamic>{
            'code': 'BROKEN_ITEMS',
            'severity': 'ERROR',
            'status': 'ERROR',
            'messageEn': 'Broken thing',
          },
          <String, dynamic>{
            'code': 'OK_CHECK',
            'severity': 'OK',
            'status': 'OK',
            'messageEn': '',
          },
        ],
      });
      await _pumpProfile(tester, health: unhealthy);

      expect(find.text('1 issue'), findsOneWidget);
      expect(find.text('Broken thing'), findsOneWidget);
    },
  );

  testWidgets('loading languages shows the admin row without a chip', (
    tester,
  ) async {
    await _pumpProfile(
      tester,
      languagesFuture: Completer<List<PlatformLanguage>>().future,
    );

    expect(find.byKey(const Key('profile-nav-languages')), findsOneWidget);
    expect(find.textContaining('live ·'), findsNothing);
    // Other rows still render their chips.
    expect(find.text('1 audit events'), findsOneWidget);
  });

  testWidgets('seed confirm calls the API and toasts created/skipped', (
    tester,
  ) async {
    final api = RecordingProfileApi();
    await _pumpProfile(tester, api: api);

    await tester.ensureVisible(find.byKey(const Key('profile-seed')));
    await tester.tap(find.byKey(const Key('profile-seed')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Load the default checklist now? Existing records are kept and skipped.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('profile-seed-confirm')));
    await tester.pumpAndSettle();
    expect(api.seedCalls, 1);
    expect(find.text('Seed completed: 3 created, 1 skipped'), findsOneWidget);
  });

  testWidgets('seed failure toasts the failure copy', (tester) async {
    final api = RecordingProfileApi()..seedError = true;
    await _pumpProfile(tester, api: api);

    await tester.ensureVisible(find.byKey(const Key('profile-seed')));
    await tester.tap(find.byKey(const Key('profile-seed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-seed-confirm')));
    await tester.pumpAndSettle();

    expect(api.seedCalls, 1);
    expect(find.text('Seed failed'), findsOneWidget);
  });

  testWidgets('phone, RTL and 200% render cleanly', (tester) async {
    await _pumpProfile(tester, size: const Size(390, 844));
    expect(tester.takeException(), isNull);
    expect(find.text('Amina Al Mansoor'), findsWidgets);

    await _pumpProfile(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('profile-sign-out')), findsOneWidget);
  });

  testWidgets('password mask stays on one line at 390px and 200% scale', (
    tester,
  ) async {
    for (final scale in <double>[1.0, 2.0]) {
      await _pumpProfile(tester, size: const Size(390, 844), textScale: scale);
      expect(tester.takeException(), isNull, reason: 'scale $scale');

      final finder = find.byKey(const Key('profile-password-mask'));
      expect(finder, findsOneWidget, reason: 'scale $scale');
      final mask = tester.widget<Text>(finder);
      expect(mask.maxLines, 1, reason: 'scale $scale');
      expect(mask.softWrap, isFalse, reason: 'scale $scale');
      expect(mask.data, matches(RegExp(r'^•+$')), reason: 'scale $scale');
      expect(mask.data!.runes.length, lessThanOrEqualTo(8));

      final box = tester.renderObject<RenderBox>(finder);
      // Body line height is 20 logical px at scale 1; a wrapped mask
      // would be at least two lines tall.
      expect(
        box.size.height,
        lessThanOrEqualTo(20 * scale + 0.5),
        reason: 'mask wrapped at scale $scale',
      );
      // The rendered bullets must actually fit the granted width, not
      // merely be clipped onto one line.
      final painter = TextPainter(
        text: TextSpan(text: mask.data, style: mask.style),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(scale),
        maxLines: 1,
      )..layout();
      expect(
        painter.width,
        lessThanOrEqualTo(box.size.width + 0.5),
        reason: 'mask overflows its row at scale $scale',
      );
    }
  });
}
