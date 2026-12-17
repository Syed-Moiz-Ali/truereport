import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/api_language_sync.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/technician_router.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

class TechnicianApp extends ConsumerWidget {
  const TechnicianApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps Accept-Language / X-Client on the shared API client in sync with
    // the bundled language the technician picked (see api_language_sync.dart).
    ref.watch(apiLanguageSyncProvider);
    // L4-01: best-effort org language scope for every selector.
    ref.watch(languageScopeSeedProvider);
    // M4-07: the technician brand source is the public endpoint by the
    // session's organisation slug (see technician_brand_source.dart).
    ref.watch(orgBrandSeedProvider);
    // M4-04: resolve the host subdomain's brand before sign-in (cache-first).
    ref.watch(tenantBrandSeedProvider);
    final brand = ref.watch(surfaceBrandProvider);
    final locale = bundledLocaleForCode(
      ref.watch(technicianBundledLocaleProvider),
    );
    final strings = ref.watch(uiStringsProvider);
    final router = ref.watch(technicianRouterProvider);
    // Web only: the tab favicon follows the organisation logo. No-op off
    // web and for unbranded organisations (the static favicon stays).
    applyBrandFavicon(
      brandFaviconHref(brand?.logoUrl, apiBaseUrl: AppEnv.baseUrl),
    );
    // No UiMessageBootstrap gate (L2-03): strings are bundled ARB, resolved
    // synchronously, so first launch paints sign-in with no network at all.
    return UiStringsScope(
      strings: strings,
      child: MaterialApp.router(
        onGenerateTitle: (context) =>
            brandDocumentTitle(brand?.brandName) ??
            UiStrings.of(context)(TechnicianKeys.appTitleTechnician),
        debugShowCheckedModeBanner: false,
        theme: BrandTheme.apply(buildTorqueTheme(AppTheme.build()), brand),
        themeMode: ThemeMode.light,
        locale: locale,
        supportedLocales: bundledSupportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          CommonLocalizations.delegate,
          TechnicianLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        builder: (context, child) => Directionality(
          textDirection: bundledIsRtlLocale(locale)
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        ),
        routerConfig: router,
      ),
    );
  }
}
