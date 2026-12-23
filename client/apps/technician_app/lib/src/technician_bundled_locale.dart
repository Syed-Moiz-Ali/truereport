import 'package:auth/auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/branding/technician_brand_source.dart';
import 'package:technician_app/src/push/device_token_api.dart';
import 'package:technician_app/src/push/push_registration.dart';
import 'package:technician_app/src/technician_providers.dart';

/// The technician app's bundled language selection (L2-03): seeded from the
/// persisted preference in `main()`, persisted on every switch, and synced
/// best-effort via `setMeLanguage` (see [technicianAppScope]).
final technicianBundledLocaleProvider = bundledLocaleProvider(
  technicianUiMessageClient,
);

/// App scope for the technician app (L2-03): bundled ARB strings, so no
/// UI-message store/fetcher exists any more — the app never fetches a
/// remote bundle at startup, which is what makes first launch work fully
/// offline. Language switches sync best-effort to `/i18n/me` through the
/// technician API; reference taxonomy keeps its on-device cache so a
/// technician can still start a job offline.
ProviderScope technicianAppScope({
  required Widget child,
  String initialLocaleCode = 'en',
  OrgBrandCache? brandCache,
}) {
  return ProviderScope(
    overrides: [
      if (brandCache != null)
        orgBrandCacheProvider.overrideWithValue(brandCache),
      // M4-07: the technician brand source is the public endpoint by the
      // session's organisation slug (§L: technicians get 403 on /org/branding).
      orgBrandAccessProvider.overrideWithValue(canReadPublicBranding),
      orgBrandFetcherProvider.overrideWith(technicianOrgBrandFetcher),
      technicianBundledLocaleProvider.overrideWith(
        () => BundledLocaleController(
          technicianUiMessageClient,
          initialCode: initialLocaleCode,
        ),
      ),
      bundledLanguageSyncProvider.overrideWith((ref) {
        final api = ref.read(technicianApiProvider);
        return (String code) async {
          try {
            await api.setMeLanguage(code);
          } catch (_) {
            // Best-effort preference sync: the local switch already applied
            // and persisted; the server copy retries on a later switch.
          }
        };
      }),
      // L4-01: read the org language subset from the existing /i18n/me with
      // the app's authenticated client (no new endpoint, no API interface
      // growth). Failure keeps every bundled language.
      bundledLanguageScopeFetcherProvider.overrideWith((ref) {
        final api = ref.watch(apiClientProvider);
        final endpoints = ref.watch(apiEndpointsProvider);
        return () async {
          final data = await api.getDynamic(endpoints.i18nMe);
          return BundledLanguageScope.fromMeJson(
            data is Map<String, dynamic> ? data : const <String, dynamic>{},
          );
        };
      }),
      referenceApiProvider.overrideWith((ref) => ref.watch(apiClientProvider)),
      referenceStoreProvider.overrideWithValue(
        SharedPreferencesReferenceStore(),
      ),
      // M1-11: sign-out wipes technician offline account data; the unsynced
      // queue is retained for management-controlled recovery.
      signOutCleanupProvider.overrideWith(
        (ref) => ref.watch(technicianSignOutCleanupProvider),
      ),
      // M5-07/REC-07: push device-token registration. No SDK ships yet
      // (founder sign-off), so the token source is the no-op; the sign-in /
      // sign-out lifecycle is wired in AuthController.
      pushRegistrationProvider.overrideWith((ref) {
        return DeviceTokenPushRegistrationProvider(
          const NoopPushTokenSource(),
          DeviceTokenApi(
            ref.watch(apiClientProvider),
            ref.watch(apiEndpointsProvider),
          ),
        );
      }),
    ],
    child: child,
  );
}

/// Bundled-ARB strings for the active bundled locale (L2-03): synchronous
/// typed-getter bridge over common + technician, English fallback built
/// into the generated classes and the bridge alike.
final uiStringsProvider = Provider<UiStrings>((ref) {
  final locale = bundledLocaleForCode(
    ref.watch(technicianBundledLocaleProvider),
  );
  final common = lookupCommonLocalizations(locale);
  final technician = lookupTechnicianLocalizations(locale);
  final isEnglish = locale.languageCode == 'en';
  return technicianBundledUiStrings(
    common,
    technician,
    englishCommon: isEnglish
        ? common
        : lookupCommonLocalizations(const Locale('en')),
    englishTechnician: isEnglish
        ? technician
        : lookupTechnicianLocalizations(const Locale('en')),
  );
});
