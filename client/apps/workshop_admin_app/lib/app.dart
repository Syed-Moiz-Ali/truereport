import 'package:auth/auth.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/api_language_sync.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';

class AdminApp extends ConsumerWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps Accept-Language / X-Client on the shared API client in sync with
    // the active locale (see api_language_sync.dart).
    ref.watch(apiLanguageSyncProvider);
    // L4-01: best-effort org language scope for every selector.
    ref.watch(languageScopeSeedProvider);
    // M4-03: refresh the organisation brand for the active tenant.
    ref.watch(orgBrandSeedProvider);
    // M4-04: resolve the host subdomain's brand before sign-in (cache-first).
    ref.watch(tenantBrandSeedProvider);
    final brand = ref.watch(surfaceBrandProvider);
    final locale = bundledLocaleForCode(
      ref.watch(workshopBundledLocaleProvider),
    );
    final strings = ref.watch(uiStringsProvider);
    // Web only: the tab favicon follows the organisation logo. No-op off
    // web and for unbranded organisations (the static favicon stays).
    applyBrandFavicon(
      brandFaviconHref(brand?.logoUrl, apiBaseUrl: AppEnv.baseUrl),
    );
    final router = ref.watch(adminRouterProvider);
    return UiStringsScope(
      strings: strings,
      child: MaterialApp.router(
        onGenerateTitle: (context) =>
            brandDocumentTitle(
              brand?.brandName,
              productLabel: strings(WorkshopAdminKeys.workshopAdminTitle),
            ) ??
            UiStrings.of(context)(WorkshopAdminKeys.appTitleAdmin),
        debugShowCheckedModeBanner: false,
        theme: wsTheme(brand: brand),
        themeMode: ThemeMode.light,
        locale: locale,
        supportedLocales: bundledSupportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          CommonLocalizations.delegate,
          WorkshopAdminLocalizations.delegate,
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
