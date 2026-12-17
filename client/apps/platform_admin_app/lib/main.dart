import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';

import 'src/platform_providers.dart';
import 'src/platform_router.dart';
import 'src/ui/pt_palette.dart';
import 'src/ui/pt_tokens.dart';
import 'src/web_url_strategy_stub.dart'
    if (dart.library.html) 'src/web_url_strategy_web.dart';

/// E2E only: Playwright drives the Flutter semantics tree.
///
/// Off by default (`--dart-define=E2E_SEMANTICS=true` turns it on), so
/// production builds are unaffected. The handle is intentionally kept for
/// the app's lifetime.
const bool _e2eSemantics = bool.fromEnvironment('E2E_SEMANTICS');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_e2eSemantics) {
    WidgetsBinding.instance.ensureSemantics();
  }
  // Shared backend url: packages/auth/app.env (same for every app).
  await AppEnv.load();
  AppEnv.assertConfiguredForRelease();
  // Date locales derive from the single bundled constant (en/ar/es/fr).
  await Future.wait([
    for (final code in bundledSupportedLanguageCodes)
      initializeDateFormatting(code),
  ]);
  configureWebUrlStrategy();
  // L2-01: UI strings are bundled ARB — no manifest/bundle fetch at startup.
  // Seed the persisted language (legacy remote key migrated) for first paint.
  final initialLocaleCode = await BundledLocaleController.loadPersistedCode(
    UiMessageClients.platformAdmin,
  );
  // M4-04: preload the tenant brand cache so a subdomain host paints its
  // cached brand without waiting on the network (apex: no tenant, unused).
  final brandCache = await OrgBrandCache.load();
  runApp(
    platformAppScope(
      initialLocaleCode: initialLocaleCode.isEmpty ? 'en' : initialLocaleCode,
      brandCache: brandCache,
      child: const PlatformAdminApp(),
    ),
  );
}

class PlatformAdminApp extends ConsumerWidget {
  const PlatformAdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(apiLanguageSyncProvider);
    // L4-01: best-effort org language scope for every selector.
    ref.watch(languageScopeSeedProvider);
    // M4-04: on a tenant subdomain the tab title/favicon follow the brand;
    // the apex keeps the platform look (§G.7: platform surfaces never take
    // a tenant theme).
    ref.watch(tenantBrandSeedProvider);
    final tenantBrand = ref.watch(tenantBrandProvider);
    final router = ref.watch(platformRouterProvider);
    final title = ref.watch(platformAppTitleProvider);
    final locale = bundledLocaleForCode(
      ref.watch(platformBundledLocaleProvider),
    );
    final strings = ref.watch(uiStringsProvider);
    applyBrandFavicon(
      brandFaviconHref(tenantBrand?.logoUrl, apiBaseUrl: AppEnv.baseUrl),
    );

    return UiStringsScope(
      strings: strings,
      child: MaterialApp.router(
        onGenerateTitle: (_) =>
            brandDocumentTitle(tenantBrand?.brandName, productLabel: title) ??
            title,
        debugShowCheckedModeBanner: false,
        theme: platformTheme(),
        locale: locale,
        supportedLocales: bundledSupportedLocales,
        localizationsDelegates: const [
          CommonLocalizations.delegate,
          PlatformAdminLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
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

ThemeData platformTheme() {
  final base = AppTheme.light;
  return base.copyWith(
    scaffoldBackgroundColor: PtPalette.canvas,
    colorScheme: base.colorScheme.copyWith(
      primary: PtPalette.accent,
      onPrimary: PtPalette.onAccent,
      surface: PtPalette.card,
      onSurface: PtPalette.ink,
      error: PtPalette.danger,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: PtPalette.card,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PtShape.card),
      ),
      titleTextStyle: Fx.text(18, 24, FontWeight.w700, 0, color: PtPalette.ink),
      contentTextStyle: Fx.text(
        14,
        20,
        FontWeight.w400,
        0,
        color: PtPalette.ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PtPalette.accent,
        foregroundColor: PtPalette.onAccent,
        disabledBackgroundColor: PtPalette.border,
        disabledForegroundColor: PtPalette.muted,
        minimumSize: const Size(44, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: Fx.text(14, 20, FontWeight.w600, 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PtShape.pill),
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: PtPalette.accent,
        foregroundColor: PtPalette.onAccent,
        minimumSize: const Size(44, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        elevation: 0,
        textStyle: Fx.text(14, 20, FontWeight.w600, 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PtShape.pill),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PtPalette.accent,
        minimumSize: const Size(44, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        side: const BorderSide(color: PtPalette.border),
        textStyle: Fx.text(14, 20, FontWeight.w600, 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PtShape.pill),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: PtPalette.accent,
        minimumSize: const Size(44, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: Fx.text(14, 20, FontWeight.w600, 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PtShape.pill),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: PtPalette.sunken,
      selectedColor: PtPalette.accentSoft,
      side: const BorderSide(color: PtPalette.border),
      shape: const StadiumBorder(),
      labelStyle: Fx.text(12, 16, FontWeight.w600, 0, color: PtPalette.ink),
      secondaryLabelStyle: Fx.text(
        12,
        16,
        FontWeight.w600,
        0,
        color: PtPalette.accent,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      constraints: const BoxConstraints(minHeight: 48),
      hintStyle: Fx.text(14, 20, FontWeight.w400, 0, color: PtPalette.muted),
      labelStyle: Fx.text(13, 18, FontWeight.w500, 0, color: PtPalette.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PtShape.field),
        borderSide: const BorderSide(color: PtPalette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PtShape.field),
        borderSide: const BorderSide(color: PtPalette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PtShape.field),
        borderSide: const BorderSide(color: PtPalette.focus, width: 2),
      ),
    ),
  );
}
