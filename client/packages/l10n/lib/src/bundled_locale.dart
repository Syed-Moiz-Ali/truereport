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

/// Raw base language code (`ar-EG` → `ar`, ` FR ` → `fr`) without the
/// unsupported-code-to-English mapping of [bundledLocaleForCode]: subset
/// parsing must never turn an unknown code into `en`.
String _rawLanguageCode(String code) {
  final normalized = code.trim().toLowerCase().replaceAll('_', '-');
  for (final part in normalized.split('-')) {
    if (part.isNotEmpty) return part;
  }
  return '';
}

/// The bundled languages a selector may offer, in
/// [bundledSupportedLanguageCodes] order (English first), from an
/// organisation subset (L4-01).
///
/// [allowedCodes] is the server's enabled-language list; null, empty, or a
/// list with no bundled code keeps every bundled language (never lock a user
/// out of the UI because of a stale tenant config).
List<BundledLanguage> bundledLanguagesFor(Iterable<String>? allowedCodes) {
  if (allowedCodes == null) return bundledLanguages;
  final allowed = allowedCodes.map(_rawLanguageCode).toSet();
  final filtered = bundledLanguages
      .where((language) => allowed.contains(language.code))
      .toList(growable: false);
  return filtered.isEmpty ? bundledLanguages : filtered;
}

/// The code a selector should show: the stored preference when it is
/// allowed, else the organisation default, else English, else the first
/// allowed language. Never blank.
String bundledEffectiveCode(
  String stored, {
  Iterable<String>? allowedCodes,
  String? defaultCode,
}) {
  final languages = bundledLanguagesFor(allowedCodes);
  final codes = languages.map((language) => language.code).toSet();
  final requested = _rawLanguageCode(stored);
  if (codes.contains(requested)) return requested;
  final fallback = _rawLanguageCode(defaultCode ?? '');
  if (codes.contains(fallback)) return fallback;
  if (codes.contains('en')) return 'en';
  return languages.first.code;
}

/// Organisation language scope for the bundled selectors (L4-01).
///
/// `allowedCodes == null` means no server scope is known (platform admin,
/// offline, or a failed `/i18n/me` read): every bundled language stays
/// selectable.
class BundledLanguageScope {
  const BundledLanguageScope({this.allowedCodes, this.defaultCode});

  final List<String>? allowedCodes;
  final String? defaultCode;

  static const BundledLanguageScope unrestricted = BundledLanguageScope();

  /// Parses the additive L4-01 fields of a `/i18n/me` payload; a missing or
  /// malformed list means "all" and an unknown default is ignored later by
  /// [bundledEffectiveCode].
  static BundledLanguageScope fromMeJson(Map<String, dynamic> json) {
    final rawAllowed = json['allowedLanguages'];
    final rawDefault = json['defaultLanguage'];
    return BundledLanguageScope(
      allowedCodes: rawAllowed is List
          ? rawAllowed.map((value) => value.toString()).toList(growable: false)
          : null,
      defaultCode: rawDefault is String ? rawDefault : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BundledLanguageScope &&
      defaultCode == other.defaultCode &&
      _listEquals(allowedCodes, other.allowedCodes);

  @override
  int get hashCode => Object.hash(defaultCode, allowedCodes?.join(','));

  static bool _listEquals(List<String>? left, List<String>? right) {
    if (left == null || right == null) return left == right;
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }
}

/// Active organisation language scope, seeded at startup from `/i18n/me`
/// and watched by every bundled language selector.
final bundledLanguageScopeProvider =
    NotifierProvider<BundledLanguageScopeController, BundledLanguageScope>(
      BundledLanguageScopeController.new,
    );

/// Holds [BundledLanguageScope]. [apply] intersects the server list with the
/// bundled constant; failures leave it unrestricted (the callers swallow
/// network errors).
class BundledLanguageScopeController extends Notifier<BundledLanguageScope> {
  @override
  BundledLanguageScope build() => BundledLanguageScope.unrestricted;

  /// Applies a server scope. An empty or fully unknown list means "all".
  void apply({Iterable<String>? allowedLanguages, String? defaultLanguage}) {
    if (allowedLanguages == null) {
      state = BundledLanguageScope.unrestricted;
      return;
    }
    final languages = bundledLanguagesFor(allowedLanguages);
    final isSubset = languages.length < bundledLanguages.length;
    final codes = languages
        .map((language) => language.code)
        .toList(growable: false);
    state = BundledLanguageScope(
      allowedCodes: isSubset ? codes : null,
      defaultCode: bundledEffectiveCode(
        '',
        allowedCodes: codes,
        defaultCode: defaultLanguage,
      ),
    );
  }

  /// [apply] from a raw `/i18n/me` payload; unknown shapes mean "all".
  void applyFromMeJson(Map<String, dynamic> json) {
    final rawAllowed = json['allowedLanguages'];
    final allowed = rawAllowed is List
        ? rawAllowed.map((value) => value.toString()).toList(growable: false)
        : null;
    final rawDefault = json['defaultLanguage'];
    apply(
      allowedLanguages: allowed,
      defaultLanguage: rawDefault is String ? rawDefault : null,
    );
  }

  /// Back to every bundled language (tests, sign-out).
  void reset() => state = BundledLanguageScope.unrestricted;
}

/// Reads the organisation language scope from `/i18n/me` (L4-01).
///
/// The default is a no-op returning null; each app scope overrides it with its
/// authenticated client so no app API interface has to grow a method. Errors
/// are swallowed by [languageScopeSeedProvider].
final bundledLanguageScopeFetcherProvider =
    Provider<Future<BundledLanguageScope?> Function()>((ref) {
      return () async => null;
    });

/// Seeds [bundledLanguageScopeProvider] once at startup from
/// [bundledLanguageScopeFetcherProvider]. Failure/offline leaves every
/// bundled language selectable (never lock users out).
final languageScopeSeedProvider = FutureProvider<void>((ref) async {
  try {
    final scope = await ref.watch(bundledLanguageScopeFetcherProvider)();
    if (scope != null) {
      ref
          .read(bundledLanguageScopeProvider.notifier)
          .apply(
            allowedLanguages: scope.allowedCodes,
            defaultLanguage: scope.defaultCode,
          );
    }
  } catch (_) {
    // Fall back to the full bundled list.
  }
});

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
