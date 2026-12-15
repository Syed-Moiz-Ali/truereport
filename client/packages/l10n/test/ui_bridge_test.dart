import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';

/// L2-01: the synchronous ARB bridge behind `UiStrings` for the platform app.
///
/// The bridge resolves the same app-visible API the remote bundle served
/// (`UiStrings(key, args)`, `raw`, flat/qualified resolvers) from the
/// generated per-locale classes, with English fallback for keys missing in
/// the active locale (gen-l10n template fallback) — never blank for a known
/// key.
UiStrings _stringsFor(Locale locale) {
  final common = lookupCommonLocalizations(locale);
  final platform = lookupPlatformAdminLocalizations(locale);
  final englishCommon = lookupCommonLocalizations(const Locale('en'));
  final englishPlatform = lookupPlatformAdminLocalizations(const Locale('en'));
  return platformBundledUiStrings(
    common,
    platform,
    englishCommon: englishCommon,
    englishPlatform: englishPlatform,
  );
}

void main() {
  test('en resolves common + platform keys and String args', () {
    final strings = _stringsFor(const Locale('en'));
    expect(strings(CommonKeys.buttonBack), 'Back');
    expect(strings(CommonKeys.authForgotPasswordTitle), 'Reset your password');
    expect(strings(PlatformAdminKeys.jobsClose), 'Close job');
    expect(strings(PlatformAdminKeys.headerTitle), 'Platform Admin');
    expect(
      strings(PlatformAdminKeys.auditTotalEvents, <String, Object?>{
        'count': '7',
      }),
      '7 events',
    );
    // Args arrive as Object? in the map API; a num arg stringifies for the
    // String-typed generated getter (platform/common params are all String).
    expect(
      strings(PlatformAdminKeys.auditTotalEvents, <String, Object?>{
        'count': 7,
      }),
      '7 events',
    );
    expect(
      strings(PlatformAdminKeys.dashDaysAgo, <String, Object?>{'count': '2'}),
      contains('2'),
    );
  });

  test('ar/es/fr resolve through generated getters (auth keys included)', () {
    for (final code in <String>['ar', 'es', 'fr']) {
      final locale = Locale(code);
      final strings = _stringsFor(locale);
      final common = lookupCommonLocalizations(locale);
      final platform = lookupPlatformAdminLocalizations(locale);
      expect(
        strings(CommonKeys.authForgotPasswordTitle),
        common.authForgotPasswordTitle,
        reason: code,
      );
      expect(strings(CommonKeys.buttonBack), common.buttonBack, reason: code);
      expect(
        strings(PlatformAdminKeys.loginSignInTitle),
        platform.loginSignInTitle,
        reason: code,
      );
      expect(strings(CommonKeys.buttonBack), isNotEmpty, reason: code);
    }
  });

  test('known key missing in locale falls back to English, never blank', () {
    // jobsClose is absent from platform_admin/es + fr (waived, L0 B1.1).
    for (final code in <String>['es', 'fr']) {
      final strings = _stringsFor(Locale(code));
      expect(strings(PlatformAdminKeys.jobsClose), 'Close job', reason: code);
    }
  });

  test(
    'by-name merged resolution: declared namespace is not the only stop',
    () {
      final strings = _stringsFor(const Locale('en'));
      // Common-declared key whose flat name lives in platform_admin only.
      expect(
        strings(const UiMessageKey.common('header.title')),
        'Platform Admin',
      );
      // Platform-declared key whose flat name lives in common only (the
      // mergedMessages order: common first, client namespace wins — and
      // there are no flat collisions between the two catalogs).
      expect(strings(const UiMessageKey.platformAdmin('button.back')), 'Back');
    },
  );

  test('raw + flat/qualified resolvers keep the map-mode contract', () {
    final strings = _stringsFor(const Locale('en'));
    expect(strings.raw('button.back'), 'Back');
    expect(strings.raw('header.title'), 'Platform Admin');
    expect(strings.raw('no.such.key'), '');
    expect(strings.resolveFlatKey('button.back'), 'Back');
    expect(strings.resolveFlatKey('header.title'), 'Platform Admin');
    // Parameterized keys have no no-arg resolution (documented divergence:
    // map mode returned the unformatted template; label-key callers in the
    // platform app only resolve paramless keys).
    expect(strings.resolveFlatKey('auditTotalEvents'), isNull);
    expect(
      strings.resolveQualifiedKey('platform_admin.header.title'),
      'Platform Admin',
    );
    expect(strings.resolveQualifiedKey('common.button.back'), 'Back');
    expect(strings.resolveQualifiedKey('bogus.header.title'), isNull);
    expect(strings.resolveQualifiedKey('nope'), isNull);
  });

  test('truly unknown key has no English template to fall back to', () {
    final strings = _stringsFor(const Locale('es'));
    // No such key in any catalog: every resolver misses, including English.
    expect(strings(const UiMessageKey.common('no.such.key')), '');
  });
}
