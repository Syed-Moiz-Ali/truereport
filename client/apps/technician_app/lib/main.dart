import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/app.dart';
import 'package:technician_app/src/technician_providers.dart';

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
  // Material's own copy (date pickers, dialogs) is localized per locale; the
  // symbols must exist before the app can render a non-English locale. Date
  // locales derive from the single bundled constant (en/ar/es/fr — the
  // technician app gains es/fr here, Q110).
  await Future.wait([
    for (final code in bundledSupportedLanguageCodes)
      initializeDateFormatting(code),
  ]);
  // Real web URLs (/jobs) instead of hash fragments (/#/jobs).
  usePathUrlStrategy();
  // L2-03: UI strings are bundled ARB — no manifest/bundle fetch at startup,
  // so first launch renders sign-in fully offline. Seed the persisted
  // language (legacy remote key migrated) for first paint.
  final initialLocaleCode = await BundledLocaleController.loadPersistedCode(
    technicianUiMessageClient,
  );
  // M4-03: preload the tenant-keyed brand cache for an instant first paint;
  // the technician source stays null until M4-05 (public branding endpoint).
  final brandCache = await OrgBrandCache.load();
  runApp(
    technicianAppScope(
      initialLocaleCode: initialLocaleCode.isEmpty ? 'en' : initialLocaleCode,
      brandCache: brandCache,
      child: const TechnicianApp(),
    ),
  );
}
