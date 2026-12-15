import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/auth/platform_login_page.dart';
import 'package:platform_admin_app/src/features/dashboard/dashboard_page.dart';
import 'package:platform_admin_app/src/features/workshops/workshops_screen.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dashboard/dashboard_test.dart';
import 'support/overrides.dart';
import 'support/shot.dart';
import 'workshops/workshops_test.dart';

/// L2-01 boot proof: the platform app renders sign-in from bundled ARB with
/// NO manifest/bundle fetch (the fetcher records + throws if ever called),
/// Arabic is RTL, and the es fallback for jobsClose is English-not-blank.
class _RecordingConfigApi implements PlatformConfigApi {
  _RecordingConfigApi({this.throwOnSync = false});

  final bool throwOnSync;
  final List<String> setMeLanguageCalls = <String>[];

  @override
  Future<MeLanguage> setMeLanguage(String code) async {
    setMeLanguageCalls.add(code);
    if (throwOnSync) throw StateError('sync boom');
    return MeLanguage.fromJson(<String, dynamic>{'language': code});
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
        ...platformBaseOverrides(
          session: null,
          bundledStrings: true,
          bundledLocale: bundledLocale,
        ),
        uiMessageFetcherProvider.overrideWithValue((path, query) async {
          fetchCalls?.add(path);
          throw StateError('manifest/bundle fetch must not happen');
        }),
      ],
      child: const PlatformAdminApp(),
    ),
  );
  await tester.pumpAndSettle();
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
        lookupPlatformAdminLocalizations(const Locale('en')).loginSignInTitle,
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
        lookupPlatformAdminLocalizations(const Locale('ar')).loginSignInTitle,
      ),
      findsWidgets,
    );
    expect(fetchCalls, isEmpty);
  });

  testWidgets('fr boot renders French sign-in copy', (tester) async {
    await _pumpApp(tester, bundledLocale: 'fr');
    expect(find.byKey(const Key('sign-in-email')), findsOneWidget);
    expect(
      find.text(
        lookupPlatformAdminLocalizations(const Locale('fr')).loginSignInTitle,
      ),
      findsWidgets,
    );
  });

  testWidgets('dashboard + workshops list render bundled locale copy', (
    tester,
  ) async {
    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('es'),
      overrides: platformBaseOverrides(
        bundledStrings: true,
        bundledLocale: 'es',
        extra: [
          overviewProvider.overrideWith((ref) async => w2OverviewFixture),
          platformDashboardProvider.overrideWith(
            (ref, days) async => w2DashboardFixture,
          ),
        ],
      ),
      child: const DashboardPage(),
    );
    expectNoEmptyText(tester);
    expect(
      find.text(
        lookupPlatformAdminLocalizations(const Locale('es')).pageDashboardTitle,
      ),
      findsWidgets,
    );

    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('fr'),
      overrides: platformBaseOverrides(
        bundledStrings: true,
        bundledLocale: 'fr',
        extra: [
          hierarchyStateProvider.overrideWith(
            (ref) async => w3aHierarchyFixture,
          ),
          timezonesProvider.overrideWith((ref) async => fixtureTimezones),
        ],
      ),
      child: const WorkshopsScreen(),
    );
    expectNoEmptyText(tester);
    expect(
      find.text(
        lookupPlatformAdminLocalizations(const Locale('fr')).navWorkshops,
      ),
      findsWidgets,
    );
    expect(find.text('Al Rashid Motors'), findsWidgets);
  });

  test('uiStringsProvider es fallback: jobsClose is English, never blank', () {
    final container = ProviderContainer(
      overrides: platformBaseOverrides(
        session: null,
        bundledStrings: true,
        bundledLocale: 'es',
      ),
    );
    addTearDown(container.dispose);
    final strings = container.read(uiStringsProvider);
    // jobsClose is absent from platform_admin/es.json (waived, L0 B1.1).
    expect(strings(PlatformAdminKeys.jobsClose), 'Close job');
    expect(
      strings(CommonKeys.authForgotPasswordTitle),
      lookupCommonLocalizations(const Locale('es')).authForgotPasswordTitle,
    );
  });

  testWidgets(
    'login language switch persists + syncs; failure does not block',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final api = _RecordingConfigApi(throwOnSync: true);
      await pumpShot(
        tester,
        bundled: true,
        locale: const Locale('en'),
        overrides: platformBaseOverrides(
          session: null,
          bundledStrings: true,
          extra: [platformConfigApiProvider.overrideWithValue(api)],
        ),
        child: const PlatformLoginPage(),
      );

      await tester.tap(find.byKey(const Key('sign-in-language-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sign-in-language-es')));
      await tester.pumpAndSettle();

      expect(api.setMeLanguageCalls, <String>['es']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('bundled_ui_language_platform_admin'), 'es');
      // Sync threw, but the local switch applied: Spanish sign-in copy renders.
      expect(
        find.text(
          lookupPlatformAdminLocalizations(const Locale('es')).loginSignInTitle,
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
