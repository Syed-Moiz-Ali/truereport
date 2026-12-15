import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ui_messages/ui_message_manifest.dart';

/// The single definition of UI languages (localization §3, Q110):
/// bundled ARB exists for en/ar/es/fr only — `de` stays out until a catalog
/// exists. Apps derive `supportedLocales`, date-locale initialization and
/// the language picker from these constants; never hardcode a second list.
const List<String> bundledSupportedLanguageCodes = <String>[
  'en',
  'ar',
  'es',
  'fr',
];

/// [bundledSupportedLanguageCodes] as [Locale]s, in the same order.
const List<Locale> bundledSupportedLocales = <Locale>[
  Locale('en'),
  Locale('ar'),
  Locale('es'),
  Locale('fr'),
];

/// One selectable UI language for bundled-mode pickers (L2-01).
class BundledLanguage {
  const BundledLanguage({
    required this.code,
    required this.name,
    required this.nativeName,
    required this.isRtl,
  });

  final String code;
  final String name;
  final String nativeName;
  final bool isRtl;
}

/// Every bundled UI language, in [bundledSupportedLanguageCodes] order.
const List<BundledLanguage> bundledLanguages = <BundledLanguage>[
  BundledLanguage(
    code: 'en',
    name: 'English',
    nativeName: 'English',
    isRtl: false,
  ),
  BundledLanguage(
    code: 'ar',
    name: 'Arabic',
    nativeName: 'العربية',
    isRtl: true,
  ),
  BundledLanguage(
    code: 'es',
    name: 'Spanish',
    nativeName: 'Español',
    isRtl: false,
  ),
  BundledLanguage(
    code: 'fr',
    name: 'French',
    nativeName: 'Français',
    isRtl: false,
  ),
];

/// Maps any language code (`ar-EG`, `FR`, …) onto a bundled locale,
/// falling back to English for unsupported codes (`de` included).
Locale bundledLocaleForCode(String code) {
  final language = code
      .trim()
      .toLowerCase()
      .replaceAll('_', '-')
      .split('-')
      .firstWhere((part) => part.isNotEmpty, orElse: () => '');
  return bundledSupportedLanguageCodes.contains(language)
      ? Locale(language)
      : const Locale('en');
}

/// Whether [code] (any form accepted by [bundledLocaleForCode]) is RTL.
bool bundledIsRtlCode(String code) =>
    bundledLocaleForCode(code).languageCode == 'ar';

/// Whether [locale] renders right-to-left under the bundled constant.
bool bundledIsRtlLocale(Locale locale) => locale.languageCode == 'ar';

/// Server preference sync hook for bundled language changes.
///
/// The default is a no-op; the platform app overrides it with a best-effort
/// `setMeLanguage` call (see `platformAppScope`). Errors are swallowed by
/// [BundledLocaleController.setLanguage] regardless of the hook.
final bundledLanguageSyncProvider = Provider<Future<void> Function(String)>((
  ref,
) {
  return (String code) async {};
});

/// Persisted bundled selection, keyed by client like the remote selection
/// was (`languageSelectionProvider`): one controller per app.
final bundledLocaleProvider =
    NotifierProvider.family<BundledLocaleController, String, String>(
      (client) => BundledLocaleController(client),
    );

/// Holds the active bundled language code for one client.
///
/// Persists every switch to SharedPreferences (so offline restarts keep the
/// choice) and syncs best-effort through [bundledLanguageSyncProvider];
/// neither persistence nor sync failures ever block or revert the switch.
class BundledLocaleController extends Notifier<String> {
  BundledLocaleController(this.client, {this.initialCode = 'en'});

  /// One of `UiMessageClients.all`.
  final String client;

  /// Code seeded at construction (main() loads the persisted preference and
  /// seeds it here so first paint already uses the right locale).
  final String initialCode;

  String get _prefsKey => 'bundled_ui_language_$client';

  @override
  String build() => bundledLocaleForCode(initialCode).languageCode;

  /// Reads the persisted preference (migrating the legacy remote key) into
  /// state. A missing/unreadable preference leaves the current code alone.
  Future<void> restore() async {
    final code = await loadPersistedCode(client);
    if (code.isNotEmpty) state = code;
  }

  /// Applies [code] locally first, then persists and syncs best-effort.
  /// Unsupported codes resolve to English (see [bundledLocaleForCode]).
  Future<void> setLanguage(String code) async {
    final normalized = bundledLocaleForCode(code).languageCode;
    state = normalized;
    try {
      await ref.read(bundledLanguageSyncProvider)(normalized);
    } catch (_) {
      // Best-effort: the server preference retries on a later switch.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, normalized);
    } catch (_) {
      // Persistence is a convenience, never a gate on the switch.
    }
  }

  /// The persisted code for [client] (new key, then the legacy remote
  /// selected-language key), validated against the bundled constant.
  /// Returns '' when nothing usable is stored.
  static Future<String> loadPersistedCode(String client) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored =
          prefs.getString('bundled_ui_language_$client') ??
          prefs.getString('ui_messages_${client}_selected_language');
      if (stored == null || stored.isEmpty) return '';
      final normalized = bundledLocaleForCode(stored).languageCode;
      return bundledSupportedLanguageCodes.contains(normalized)
          ? normalized
          : '';
    } catch (_) {
      return '';
    }
  }
}

/// A manifest-shaped view of [bundledLanguages] for frozen screens that
/// still read `platformUiManifestProvider` (languages desk, coverage).
/// The platform app no longer fetches a real manifest (L2-01).
UiMessageManifest bundledUiManifest() {
  return UiMessageManifest.fromJson(<String, dynamic>{
    'defaultLanguage': 'en',
    'namespaceVersions': <String, int>{},
    'languages': <Map<String, dynamic>>[
      for (final language in bundledLanguages)
        <String, dynamic>{
          'code': language.code,
          'name': language.name,
          'nativeName': language.nativeName,
          'direction': language.isRtl ? 'RTL' : 'LTR',
        },
    ],
  });
}
