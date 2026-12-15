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

/// L2-02: workshop section — common + workshop_admin, same composed shape.
UiStrings _workshopStringsFor(Locale locale) {
  final common = lookupCommonLocalizations(locale);
  final workshop = lookupWorkshopAdminLocalizations(locale);
  final englishCommon = lookupCommonLocalizations(const Locale('en'));
  final englishWorkshop = lookupWorkshopAdminLocalizations(const Locale('en'));
  return workshopBundledUiStrings(
    common,
    workshop,
    englishCommon: englishCommon,
    englishWorkshop: englishWorkshop,
  );
}

/// L2-03: technician section — common + technician, same composed shape.
UiStrings _technicianStringsFor(Locale locale) {
  final common = lookupCommonLocalizations(locale);
  final technician = lookupTechnicianLocalizations(locale);
  final englishCommon = lookupCommonLocalizations(const Locale('en'));
  final englishTechnician = lookupTechnicianLocalizations(const Locale('en'));
  return technicianBundledUiStrings(
    common,
    technician,
    englishCommon: englishCommon,
    englishTechnician: englishTechnician,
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

  // --- L2-02: workshop_admin section ---

  test('workshop en resolves workshop + common keys', () {
    final strings = _workshopStringsFor(const Locale('en'));
    expect(strings(WorkshopAdminKeys.appTitleAdmin), isNotEmpty);
    expect(strings(CommonKeys.buttonBack), 'Back');
    expect(strings(CommonKeys.authForgotPasswordTitle), 'Reset your password');
    expect(
      strings(WorkshopAdminKeys.signInTitle),
      lookupWorkshopAdminLocalizations(const Locale('en')).signInTitle,
    );
  });

  test('workshop SignInKeys flat names resolve via the workshop catalog', () {
    // packages/auth SignInKeys are UiMessageKey.common('<flat>') by name;
    // the flat names live in workshop_admin (not common), so only the
    // merged by-name lookup finds them. (l10n cannot import auth, so the
    // flat names are spelled out here; workshop app tests pin the real
    // SignInKeys constants.)
    final strings = _workshopStringsFor(const Locale('en'));
    expect(strings(const UiMessageKey.common('appTitle')), 'TrueReport');
    expect(
      strings(const UiMessageKey.common('roleWorkshopAdmin')),
      'Workshop Admin',
    );
    expect(strings(const UiMessageKey.common('signOut')), 'Sign out');
    expect(strings(const UiMessageKey.common('showPassword')), 'Show password');
    expect(
      strings.raw('signInExampleProgress', <String, Object?>{
        'done': '1',
        'total': '2',
        'percent': '50',
      }),
      isNotEmpty,
    );
  });

  test('workshop ar/es/fr resolve through generated getters', () {
    for (final code in <String>['ar', 'es', 'fr']) {
      final locale = Locale(code);
      final strings = _workshopStringsFor(locale);
      final workshop = lookupWorkshopAdminLocalizations(locale);
      expect(
        strings(WorkshopAdminKeys.signInTitle),
        workshop.signInTitle,
        reason: code,
      );
      expect(
        strings(WorkshopAdminKeys.settings),
        workshop.settings,
        reason: code,
      );
      expect(strings(CommonKeys.buttonBack), isNotEmpty, reason: code);
      expect(strings(WorkshopAdminKeys.signInTitle), isNotEmpty, reason: code);
    }
  });

  test('workshop waived ar key falls back to English, never blank', () {
    // dashJobsCount ar is omitted from the ARB (waived ICU-invalid value,
    // arb/l10n-waivers.json); the ar generated class carries the English
    // plural and the bridge English fallback agrees.
    final strings = _workshopStringsFor(const Locale('ar'));
    expect(
      strings(WorkshopAdminKeys.dashJobsCount, <String, Object?>{'count': 5}),
      '5 jobs',
    );
    expect(
      strings(WorkshopAdminKeys.templateItemsCount, <String, Object?>{
        'count': 1,
      }),
      isNotEmpty,
    );
  });

  test('workshop num params convert int/double/String; unparsable -> 0', () {
    // Workshop abstracts type plural counts as `num` (no int-typed
    // getters exist in any namespace today, so the generator's `_ni`
    // helper stays unused until one appears; `_n` covers int + double).
    final strings = _workshopStringsFor(const Locale('en'));
    // int arg (the templates_tab call site passes an int itemCount).
    expect(
      strings(WorkshopAdminKeys.dashJobsCount, <String, Object?>{'count': 5}),
      '5 jobs',
    );
    expect(
      strings(WorkshopAdminKeys.dashJobsCount, <String, Object?>{'count': 1}),
      '1 job',
    );
    // double arg.
    expect(
      strings(WorkshopAdminKeys.dashJobsCount, <String, Object?>{'count': 2.5}),
      '2.5 jobs',
    );
    // Numeric String parses both ways.
    expect(
      strings(WorkshopAdminKeys.dashJobsCount, <String, Object?>{'count': '7'}),
      '7 jobs',
    );
    expect(
      strings(WorkshopAdminKeys.templateItemsCount, <String, Object?>{
        'count': '3',
      }),
      '3 items',
    );
    // Unparsable and missing both degrade to 0 (documented _n contract),
    // which selects the =0 clause instead of throwing or blanking.
    expect(
      strings(WorkshopAdminKeys.templateItemsCount, <String, Object?>{
        'count': 'abc',
      }),
      'No items',
    );
    expect(strings(WorkshopAdminKeys.templateItemsCount), 'No items');
    // Same conversions in a non-English locale.
    final es = _workshopStringsFor(const Locale('es'));
    expect(
      es(WorkshopAdminKeys.dashJobsCount, <String, Object?>{'count': 4}),
      '4 trabajos',
    );
  });

  test('workshop flat/qualified resolvers keep the map-mode contract', () {
    final strings = _workshopStringsFor(const Locale('en'));
    expect(strings.raw('button.back'), 'Back');
    expect(strings.raw('no.such.key'), '');
    expect(strings.resolveFlatKey('button.back'), 'Back');
    // Parameterized (num) keys have no no-arg resolution.
    expect(strings.resolveFlatKey('dashJobsCount'), isNull);
    expect(
      strings.resolveQualifiedKey('workshop_admin.settings'),
      lookupWorkshopAdminLocalizations(const Locale('en')).settings,
    );
    expect(strings.resolveQualifiedKey('common.button.back'), 'Back');
    expect(strings.resolveQualifiedKey('bogus.settings'), isNull);
  });

  test('platform section is unchanged by the workshop extension', () {
    // The L2-01 platform bridge must keep resolving exactly as before.
    final strings = _stringsFor(const Locale('en'));
    expect(strings(PlatformAdminKeys.headerTitle), 'Platform Admin');
    expect(strings(CommonKeys.buttonBack), 'Back');
    expect(
      strings(PlatformAdminKeys.auditTotalEvents, <String, Object?>{
        'count': 7,
      }),
      '7 events',
    );
  });

  // --- L2-03: technician section ---

  test('technician en resolves technician + common keys', () {
    final strings = _technicianStringsFor(const Locale('en'));
    expect(strings(CommonKeys.buttonBack), 'Back');
    expect(strings(CommonKeys.authForgotPasswordTitle), 'Reset your password');
    expect(
      strings(TechnicianKeys.appTitleTechnician),
      lookupTechnicianLocalizations(const Locale('en')).appTitleTechnician,
    );
    expect(
      strings(TechnicianKeys.technicianBayTitle),
      lookupTechnicianLocalizations(const Locale('en')).technicianBayTitle,
    );
    expect(strings(TechnicianKeys.technicianBayTitle), isNotEmpty);
  });

  test('technician ar/es/fr resolve through generated getters', () {
    for (final code in <String>['ar', 'es', 'fr']) {
      final locale = Locale(code);
      final strings = _technicianStringsFor(locale);
      final technician = lookupTechnicianLocalizations(locale);
      expect(
        strings(TechnicianKeys.technicianBayTitle),
        technician.technicianBayTitle,
        reason: code,
      );
      expect(
        strings(TechnicianKeys.technicianSignInHeadline),
        technician.technicianSignInHeadline,
        reason: code,
      );
      expect(strings(CommonKeys.buttonBack), isNotEmpty, reason: code);
      expect(
        strings(TechnicianKeys.technicianBayTitle),
        isNotEmpty,
        reason: code,
      );
    }
  });

  test('technicianScoreHint missing in ar falls back to English', () {
    // technicianScoreHint has no ar translation (waived missing-in-locale,
    // arb/l10n-waivers.json); the ar generated class carries the English
    // template and the bridge English fallback agrees — never blank.
    final strings = _technicianStringsFor(const Locale('ar'));
    final english = lookupTechnicianLocalizations(const Locale('en'))
        .technicianScoreHint('5', '10');
    expect(english, contains('5'));
    expect(english, contains('10'));
    expect(
      strings(TechnicianKeys.technicianScoreHint, <String, Object?>{
        'min': '5',
        'max': '10',
      }),
      english,
    );
    expect(
      strings(TechnicianKeys.technicianScoreHint, <String, Object?>{
        'min': '5',
        'max': '10',
      }),
      isNotEmpty,
    );
  });

  test('technicianDetectedCount waived ar key falls back to English', () {
    // technicianDetectedCount ar was ICU-invalid and omitted in the L1-01
    // conversion (waived icu-validity-fix); English plural applies.
    final strings = _technicianStringsFor(const Locale('ar'));
    final english = lookupTechnicianLocalizations(const Locale('en'));
    expect(
      strings(TechnicianKeys.technicianDetectedCount, <String, Object?>{
        'count': 3,
      }),
      english.technicianDetectedCount(3),
    );
    expect(
      strings(TechnicianKeys.technicianDetectedCount, <String, Object?>{
        'count': 1,
      }),
      english.technicianDetectedCount(1),
    );
    expect(
      strings(TechnicianKeys.technicianDetectedCount, <String, Object?>{
        'count': 3,
      }),
      isNotEmpty,
    );
  });

  test('technician num params convert int/double/String; unparsable -> 0', () {
    final strings = _technicianStringsFor(const Locale('en'));
    final english = lookupTechnicianLocalizations(const Locale('en'));
    expect(
      strings(TechnicianKeys.technicianDetectedCount, <String, Object?>{
        'count': 5,
      }),
      english.technicianDetectedCount(5),
    );
    expect(
      strings(TechnicianKeys.technicianDetectedCount, <String, Object?>{
        'count': '7',
      }),
      english.technicianDetectedCount(7),
    );
    expect(
      strings(TechnicianKeys.technicianDetectedCount, <String, Object?>{
        'count': 'abc',
      }),
      english.technicianDetectedCount(0),
    );
    expect(
      strings(TechnicianKeys.technicianDetectedCount),
      english.technicianDetectedCount(0),
    );
  });

  test('technician notification.* flat keys resolve via the flat path', () {
    // Server inbox items carry dynamic types (JOB_ASSIGNED, ...); the
    // technician inbox resolves them through UiStrings.raw('notification.x')
    // (inbox_format.dart). Those flat keys are parameterless technician
    // catalog entries, so the merged bridge serves them in every locale.
    final english = _technicianStringsFor(const Locale('en'));
    expect(
      english.raw('notification.JOB_ASSIGNED'),
      lookupTechnicianLocalizations(const Locale('en')).notificationJOBASSIGNED,
    );
    expect(english.raw('notification.JOB_ASSIGNED'), 'Inspection assigned');
    expect(
      english.resolveFlatKey('notification.JOB_ASSIGNED'),
      'Inspection assigned',
    );
    expect(
      english.resolveQualifiedKey('technician.notification.JOB_ASSIGNED'),
      'Inspection assigned',
    );
    for (final code in <String>['ar', 'es', 'fr']) {
      final strings = _technicianStringsFor(Locale(code));
      expect(
        strings.raw('notification.JOB_ASSIGNED'),
        lookupTechnicianLocalizations(Locale(code)).notificationJOBASSIGNED,
        reason: code,
      );
      expect(
        strings.raw('notification.JOB_ASSIGNED'),
        isNotEmpty,
        reason: code,
      );
    }
    // Parameterized keys have no no-arg resolution (same documented
    // divergence as platform/workshop).
    expect(english.resolveFlatKey('technicianDetectedCount'), isNull);
    expect(english.resolveFlatKey('technicianScoreHint'), isNull);
  });

  test(
    'platform + workshop sections unchanged by the technician extension',
    () {
      // The L2-01/L2-02 bridges must keep resolving exactly as before.
      final platform = _stringsFor(const Locale('en'));
      expect(platform(PlatformAdminKeys.headerTitle), 'Platform Admin');
      expect(platform(CommonKeys.buttonBack), 'Back');
      final workshop = _workshopStringsFor(const Locale('en'));
      expect(workshop(CommonKeys.buttonBack), 'Back');
      expect(
        workshop(WorkshopAdminKeys.dashJobsCount, <String, Object?>{
          'count': 5,
        }),
        '5 jobs',
      );
    },
  );
}
