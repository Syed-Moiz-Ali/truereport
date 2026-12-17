import 'package:auth/auth.dart';
import 'package:workshop_admin_app/app.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:l10n/ui_strings.dart';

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
  // Material's own copy (date pickers, dialogs) is localized per locale; the
  // symbols must exist before the app can render a non-English locale. Date
  // locales derive from the single bundled constant (en/ar/es/fr — no `de`,
  // Q110).
  await Future.wait([
    for (final code in bundledSupportedLanguageCodes)
      initializeDateFormatting(code),
  ]);
  configureWebUrlStrategy();
  // L2-02: UI strings are bundled ARB — no manifest/bundle fetch at startup.
  // Seed the persisted language (legacy remote key migrated) for first paint.
  final initialLocaleCode = await BundledLocaleController.loadPersistedCode(
    adminUiMessageClient,
  );
  // M4-03: preload the tenant-keyed brand cache so the first paint resolves
  // the last fetched brand without waiting on the network.
  final brandCache = await OrgBrandCache.load();
  runApp(
    workshopAppScope(
      initialLocaleCode: initialLocaleCode.isEmpty ? 'en' : initialLocaleCode,
      brandCache: brandCache,
      child: const AdminApp(),
    ),
  );
}
