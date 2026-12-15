import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workshop_admin_app/app.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/auth/workshop_login_page.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';

import 'support/overrides.dart';
import 'support/shot.dart';

/// L2-02 boot proof: the workshop app renders sign-in from bundled ARB with
/// NO manifest/bundle fetch (the fetcher records + throws if ever called),
/// Arabic is RTL, the waived ar key falls back to English, and switches
/// persist + sync best-effort.
class _RecordingAdminApi implements AdminApi {
  _RecordingAdminApi({this.throwOnSync = false});

  final bool throwOnSync;
  final List<String> setMeLanguageCalls = <String>[];

  @override
  Future<void> setMeLanguage(String code) async {
    setMeLanguageCalls.add(code);
    if (throwOnSync) throw StateError('sync boom');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required String bundledLocale,
  List<String>? fetchCalls,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...workshopOverrides(activeLanguage: bundledLocale, signedOut: true),
        uiMessageFetcherProvider.overrideWithValue((path, query) async {
          fetchCalls?.add(path);
          throw StateError('manifest/bundle fetch must not happen');
        }),
      ],
      child: const AdminApp(),
    ),
  );
  await tester.pumpAndSettle();
}

ProviderContainer _container({String locale = 'en', _RecordingAdminApi? api}) {
  return ProviderContainer(
    overrides: [
      ...workshopOverrides(activeLanguage: locale),
      if (api != null) ...[
        adminApiProvider.overrideWithValue(api),
        // Mirrors workshopAppScope's sync wiring.
        bundledLanguageSyncProvider.overrideWith((ref) {
          final adminApi = ref.read(adminApiProvider);
          return (String code) async => adminApi.setMeLanguage(code);
        }),
      ],
    ],
  );
}

void main() {
  testWidgets('boot renders sign-in with zero manifest/bundle fetches', (
    tester,
  ) async {
    final fetchCalls = <String>[];
    await _pumpApp(tester, bundledLocale: 'en', fetchCalls: fetchCalls);
    expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('en')).signInTitle,
      ),
      findsWidgets,
    );
    expect(fetchCalls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ar boot is RTL with Arabic sign-in copy', (tester) async {
    final fetchCalls = <String>[];
    await _pumpApp(tester, bundledLocale: 'ar', fetchCalls: fetchCalls);
    expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
    final element = tester.element(find.byKey(const Key('sign-in-email')));
    expect(Directionality.of(element), TextDirection.rtl);
    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('ar')).signInTitle,
      ),
      findsWidgets,
    );
    expect(fetchCalls, isEmpty);
  });

  for (final code in bundledSupportedLanguageCodes) {
    testWidgets('sign-in $code renders generated strings', (tester) async {
      await pumpShot(
        tester,
        bundled: true,
        locale: Locale(code),
        overrides: workshopOverrides(activeLanguage: code, signedOut: true),
        child: const WorkshopLoginPage(),
      );
      expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
      expect(
        find.text(lookupWorkshopAdminLocalizations(Locale(code)).signInTitle),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('overview es renders bundled locale copy', (tester) async {
    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('es'),
      size: const Size(1440, 960),
      overrides: workshopOverrides(activeLanguage: 'es'),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('es')).dashNeedsYou,
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('jobs fr renders bundled locale copy', (tester) async {
    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('fr'),
      size: const Size(1440, 960),
      overrides: workshopOverrides(activeLanguage: 'fr'),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    expect(
      find.text(lookupWorkshopAdminLocalizations(const Locale('fr')).jobsTab),
      findsWidgets,
    );
    expect(find.text('TR-2026-0412'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test(
    'uiStringsProvider ar fallback: dashJobsCount is English, never blank',
    () {
      final container = _container(locale: 'ar');
      addTearDown(container.dispose);
      final strings = container.read(uiStringsProvider);
      // dashJobsCount ar is omitted from the ARB (waived, l10n-waivers.json).
      expect(
        strings(WorkshopAdminKeys.dashJobsCount, <String, Object?>{'count': 5}),
        '5 jobs',
      );
      // Num-param key through the app provider in ar (en plural text carried
      // by the generated ar class for the waived key).
      expect(
        strings(WorkshopAdminKeys.templateItemsCount, <String, Object?>{
          'count': 3,
        }),
        lookupWorkshopAdminLocalizations(const Locale('ar'))
            .templateItemsCount(3),
      );
      expect(
        strings(CommonKeys.authForgotPasswordTitle),
        lookupCommonLocalizations(const Locale('ar')).authForgotPasswordTitle,
      );
    },
  );

  test('SignInKeys flat names resolve via the workshop catalog', () {
    final container = _container();
    addTearDown(container.dispose);
    final strings = container.read(uiStringsProvider);
    // packages/auth SignInKeys are common-declared by-name keys; the flat
    // names live in workshop_admin, so they resolve only through the
    // merged bridge (they were '' under the platform bridge, L2-01).
    expect(strings(SignInKeys.appTitle), 'TrueReport');
    expect(strings(SignInKeys.roleWorkshopAdmin), 'Workshop Admin');
    expect(strings(SignInKeys.signOut), 'Sign out');
    expect(strings(SignInKeys.showPassword), 'Show password');
  });

  test('language switch persists + syncs; failure does not block', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final api = _RecordingAdminApi(throwOnSync: true);
    final container = _container(api: api);
    addTearDown(container.dispose);
    final controller = container.read(workshopBundledLocaleProvider.notifier);
    await controller.setLanguage('es');
    expect(api.setMeLanguageCalls, <String>['es']);
    expect(container.read(workshopBundledLocaleProvider), 'es');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('bundled_ui_language_workshop_admin'), 'es');
  });

  test('de is excluded: constant is en/ar/es/fr, de seeds to en', () {
    // Indirect date-init assertion (documented, like L2-01): workshop
    // main() calls initializeDateFormatting for every code in
    // bundledSupportedLanguageCodes, so pinning the constant pins the
    // date-init list (no `de`, Q110).
    expect(bundledSupportedLanguageCodes, <String>['en', 'ar', 'es', 'fr']);
    expect(
      bundledSupportedLocales.map((locale) => locale.languageCode).toList(),
      bundledSupportedLanguageCodes,
    );
    expect(bundledSupportedLanguageCodes, isNot(contains('de')));
    final container = _container(locale: 'de');
    addTearDown(container.dispose);
    expect(container.read(workshopBundledLocaleProvider), 'en');
  });
}
