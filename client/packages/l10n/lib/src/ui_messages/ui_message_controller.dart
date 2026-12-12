import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui_strings.dart';
import 'ui_message_api.dart';
import 'ui_message_cache.dart';
import 'ui_message_key.dart';
import 'ui_message_manifest.dart';

/// Persistence for the selected language and downloaded catalogs.
///
/// Defaults to in-memory; apps may override it with a durable store.
final uiMessageStoreProvider = Provider<UiMessageStore>((ref) {
  return InMemoryUiMessageStore();
});

/// The HTTP transport used to fetch manifest/bundle payloads.
///
/// Apps override this once with a fetcher backed by their `ApiClient`.
final uiMessageFetcherProvider = Provider<UiMessageFetcher>((ref) {
  throw UnsupportedError(
    'uiMessageFetcherProvider must be overridden with a real fetcher',
  );
});

/// One API bound to a client: `/api/v1/i18n/ui-messages/{client}/...`.
final uiMessageApiProvider = Provider.family<UiMessageApi, String>((
  ref,
  client,
) {
  return UiMessageApi.forClient(client, ref.watch(uiMessageFetcherProvider));
});

final uiMessageCacheProvider = Provider.family<UiMessageCache, String>((
  ref,
  client,
) {
  return UiMessageCache(ref.watch(uiMessageStoreProvider), client: client);
});

/// THE language selection provider. Keyed by client so every app shares the
/// same implementation and only the client name differs.
final languageSelectionProvider =
    NotifierProvider.family<UiMessageController, UiMessageState, String>(
      UiMessageController.new,
    );

/// Platform Admin's binding of the shared provider.
final uiMessageControllerProvider = languageSelectionProvider(
  UiMessageClients.platformAdmin,
);

/// Flat, fallback-filled messages for the active language of [client].
final uiMessageMessagesProvider = Provider.family<Map<String, String>, String>((
  ref,
  client,
) {
  final ready = ref.watch(
    languageSelectionProvider(client).select((state) => state.ready),
  );
  ref.watch(
    languageSelectionProvider(client).select((state) => state.revision),
  );
  if (!ready) return const <String, String>{};
  return ref.read(languageSelectionProvider(client).notifier).mergedMessages();
});

/// Resolved [UiStrings] for [client], memoized per bundle revision.
final clientUiStringsProvider = Provider.family<UiStrings, String>((ref, client) {
  return UiStrings.fromMessages(ref.watch(uiMessageMessagesProvider(client)));
});

/// The Locale that belongs to the language the user actually picked.
///
/// `localeProvider` is the product default (English); this follows the manifest
/// selection, so Material's own copy, date pickers and `Accept-Language` change
/// with the interface instead of staying English.
final uiLocaleProvider = Provider.family<Locale, String>((ref, client) {
  final selection = ref.watch(languageSelectionProvider(client));
  final code =
      selection.manifest?.languageFor(selection.activeLanguage)?.code ??
      selection.activeLanguage;
  return localeForLanguage(code);
});

/// Flutter-supported locales for every language the server advertises.
///
/// Built-in Material and Cupertino copy (date pickers, dialogs, tooltips) is
/// localized per locale, so the list must follow the manifest rather than a
/// fixed language pair. The active locale is always present, and a manifest
/// that is still loading (or empty) falls back to English.
final supportedLocalesProvider = Provider.family<List<Locale>, String>((
  ref,
  client,
) {
  final selection = ref.watch(languageSelectionProvider(client));
  final locale = ref.watch(uiLocaleProvider(client));
  return supportedLocalesFor(selection.manifest, locale);
});

class UiMessageState {
  const UiMessageState({
    this.manifest,
    this.activeLanguage = 'en',
    this.defaultLanguage = 'en',
    this.ready = false,
    this.booting = false,
    this.refreshing = false,
    this.bootError,
    this.revision = 0,
  });

  final UiMessageManifest? manifest;
  final String activeLanguage;
  final String defaultLanguage;
  final bool ready;
  final bool booting;
  final bool refreshing;
  final Object? bootError;
  final int revision;

  bool get hasCache => manifest != null;

  UiMessageState copyWith({
    UiMessageManifest? manifest,
    String? activeLanguage,
    String? defaultLanguage,
    bool? ready,
    bool? booting,
    bool? refreshing,
    Object? bootError,
    bool clearBootError = false,
    int? revision,
  }) {
    return UiMessageState(
      manifest: manifest ?? this.manifest,
      activeLanguage: activeLanguage ?? this.activeLanguage,
      defaultLanguage: defaultLanguage ?? this.defaultLanguage,
      ready: ready ?? this.ready,
      booting: booting ?? this.booting,
      refreshing: refreshing ?? this.refreshing,
      bootError: clearBootError ? null : bootError ?? this.bootError,
      revision: revision ?? this.revision,
    );
  }
}

class UiMessageController extends Notifier<UiMessageState> {
  UiMessageController(this.client);

  static const int downloadConcurrency = 3;

  /// One of `UiMessageClients.all`.
  final String client;

  bool _bootstrapStarted = false;
  bool _bootInFlight = false;

  @override
  UiMessageState build() => const UiMessageState();

  UiMessageCache get _cache => ref.read(uiMessageCacheProvider(client));

  UiMessageApi get _api => ref.read(uiMessageApiProvider(client));

  /// Client namespace first, then shared `common`: a bare key prefers the
  /// client-specific value.
  List<String> get _namespaces =>
      UiMessageClients.namespacesFor(client).reversed.toList(growable: false);

  Future<void> bootstrap() async {
    if (_bootInFlight) return;
    if (_bootstrapStarted && state.ready) {
      await refresh();
      return;
    }
    _bootInFlight = true;
    _bootstrapStarted = true;
    state = state.copyWith(booting: true, clearBootError: true);
    try {
      await _cache.restore();
      final preferred = await _cache.restoreSelectedLanguage();
      final restored = _cache.manifest;
      if (restored != null && !_cache.isEmpty) {
        final active = _resolveActive(
          restored,
          preferred ?? state.activeLanguage,
        );
        state = state.copyWith(
          manifest: restored,
          activeLanguage: active,
          defaultLanguage: restored.defaultLanguage,
          ready: _cache.hasCatalog(active),
          booting: false,
          revision: state.revision + 1,
        );
      }
      try {
        final manifest = await _api.manifest();
        await _cache.saveManifest(manifest);
        final active = _resolveActive(
          manifest,
          preferred ?? state.activeLanguage,
        );
        final priority = <String>{active, manifest.defaultLanguage};
        await _syncLanguages(
          manifest,
          onlyStale: true,
          onlyCodes: priority,
        );
        final usable = _usableLanguage(manifest, active);
        if (usable == null) {
          throw StateError('No usable UI message catalog');
        }
        state = state.copyWith(
          manifest: manifest,
          activeLanguage: usable,
          defaultLanguage: manifest.defaultLanguage,
          ready: true,
          booting: false,
          clearBootError: true,
          revision: state.revision + 1,
        );
        // Sync remaining advertised languages in the background so cold start
        // first-paint is never blocked by unused locales.
        unawaited(
          _syncLanguages(manifest, onlyStale: true, skipCodes: priority),
        );
      } catch (error) {
        final fallback = _usableLanguage(restored, state.activeLanguage);
        if (restored != null && fallback != null) {
          state = state.copyWith(
            manifest: restored,
            activeLanguage: fallback,
            ready: true,
            booting: false,
            bootError: error,
            revision: state.revision + 1,
          );
        } else {
          state = state.copyWith(
            booting: false,
            ready: false,
            bootError: error,
          );
        }
      }
    } finally {
      _bootInFlight = false;
    }
  }

  Future<void> refresh() async {
    final manifest = state.manifest;
    if (!state.ready || manifest == null || state.refreshing) return;
    state = state.copyWith(refreshing: true);
    try {
      final fresh = await _api.manifest();
      await _cache.saveManifest(fresh);
      await _syncLanguages(fresh, onlyStale: true);
      final active = _resolveActive(fresh, state.activeLanguage);
      final usable = _usableLanguage(fresh, active) ?? state.activeLanguage;
      state = state.copyWith(
        manifest: fresh,
        activeLanguage: usable,
        defaultLanguage: fresh.defaultLanguage,
        refreshing: false,
        revision: state.revision + 1,
      );
    } catch (_) {
      state = state.copyWith(refreshing: false);
    }
  }

  Future<bool> useLanguage(String code) async {
    final manifest = state.manifest;
    if (manifest != null && manifest.languageFor(code) == null) {
      _warnMissing('language "$code" is not in the manifest');
      return _activateFallback(manifest);
    }
    if (_cache.hasCatalog(code)) {
      state = state.copyWith(
        activeLanguage: code,
        revision: state.revision + 1,
      );
      await _cache.saveSelectedLanguage(code);
      if (manifest != null) {
        final expected = manifest.expectedVersions(code);
        if (expected.isEmpty || !_cache.isFresh(code, expected)) {
          unawaited(_downloadOne(manifest, code));
        }
      }
      return true;
    }
    if (manifest == null) return false;
    final downloaded = await _downloadOne(manifest, code);
    if (downloaded) {
      state = state.copyWith(
        activeLanguage: code,
        revision: state.revision + 1,
      );
      await _cache.saveSelectedLanguage(code);
      return true;
    }
    _warnMissing('language "$code" failed to load');
    return _activateFallback(manifest);
  }

  @visibleForTesting
  String resolveByString(String key) {
    final resolved = _resolve(key, state.activeLanguage);
    if (resolved != null) return resolved;
    if (state.activeLanguage != state.defaultLanguage) {
      final fallback = _resolve(key, state.defaultLanguage);
      if (fallback != null) return fallback;
    }
    _warnMissing('key "$key"');
    return key;
  }

  @visibleForTesting
  String resolveArgsByString(String key, Map<String, Object?> args) {
    var value = resolveByString(key);
    args.forEach((name, arg) {
      value = value.replaceAll('{$name}', '${arg ?? ''}');
    });
    return value;
  }

  String tKey(UiMessageKey key) {
    final resolved = _resolveKey(key, state.activeLanguage);
    if (resolved != null) return resolved;
    if (state.activeLanguage != state.defaultLanguage) {
      final fallback = _resolveKey(key, state.defaultLanguage);
      if (fallback != null) return fallback;
    }
    _warnMissing('key "${key.qualified}"');
    return key.qualified;
  }

  String tArgsKey(UiMessageKey key, Map<String, Object?> args) {
    var value = tKey(key);
    args.forEach((name, arg) {
      value = value.replaceAll('{$name}', '${arg ?? ''}');
    });
    return value;
  }

  String directionFor(String code) {
    final language = state.manifest?.languageFor(code);
    return language?.direction ?? 'ltr';
  }

  /// Flat messages for the active language, English-filled per key.
  ///
  /// Keys from `common` are applied first so the client namespace wins on a
  /// collision, matching the backend's `messages` contract.
  Map<String, String> mergedMessages() {
    final active = state.activeLanguage;
    final fallback = state.defaultLanguage;
    final namespaces = UiMessageClients.namespacesFor(client);
    final merged = <String, String>{};
    for (final language in <String>[fallback, active]) {
      for (final namespace in namespaces) {
        final snapshot = _cache.snapshot(language)[namespace];
        if (snapshot == null) continue;
        merged.addAll(snapshot);
      }
    }
    // Keep values that only exist in non-standard namespaces.
    for (final language in <String>[fallback, active]) {
      for (final entry in _cache.snapshot(language).entries) {
        if (namespaces.contains(entry.key)) continue;
        merged.addAll(entry.value);
      }
    }
    return merged;
  }

  String? _resolve(String key, String language) {
    final namespaced = _splitKey(key);
    if (namespaced != null) {
      return _cache.lookup(language, namespaced.$1, namespaced.$2);
    }
    for (final namespace in _namespaces) {
      final value = _cache.lookup(language, namespace, key);
      if (value != null) return value;
    }
    return null;
  }

  String? _resolveKey(UiMessageKey key, String language) {
    return _cache.lookup(language, key.namespace, key.key);
  }

  (String, String)? _splitKey(String key) {
    final dot = key.indexOf('.');
    if (dot <= 0) return null;
    final head = key.substring(0, dot);
    if (UiMessageClients.isKnown(head) || head == 'common') {
      return (head, key.substring(dot + 1));
    }
    return null;
  }

  String _resolveActive(UiMessageManifest? manifest, String current) {
    if (manifest == null) return current;
    if (manifest.languageFor(current) != null) return current;
    return manifest.defaultLanguage;
  }

  String? _usableLanguage(UiMessageManifest? manifest, String preferred) {
    if (_cache.hasCatalog(preferred)) return preferred;
    final fallback = manifest?.defaultLanguage ?? state.defaultLanguage;
    if (_cache.hasCatalog(fallback)) return fallback;
    return null;
  }

  Future<bool> _activateFallback(UiMessageManifest manifest) async {
    final fallback = manifest.defaultLanguage;
    if (_cache.hasCatalog(fallback)) {
      state = state.copyWith(
        activeLanguage: fallback,
        revision: state.revision + 1,
      );
      await _cache.saveSelectedLanguage(fallback);
      return false;
    }
    return false;
  }

  Future<void> _syncLanguages(
    UiMessageManifest manifest, {
    required bool onlyStale,
    Set<String>? onlyCodes,
    Set<String> skipCodes = const <String>{},
  }) async {
    final codes = manifest.codes.where((code) {
      if (skipCodes.contains(code)) return false;
      if (onlyCodes != null && !onlyCodes.contains(code)) return false;
      return true;
    }).toList(growable: false);
    for (var i = 0; i < codes.length; i += downloadConcurrency) {
      final end = (i + downloadConcurrency).clamp(0, codes.length);
      final chunk = codes.sublist(i, end);
      await Future.wait(
        chunk.map((code) async {
          if (onlyStale) {
            final expected = manifest.expectedVersions(code);
            if (expected.isNotEmpty && _cache.isFresh(code, expected)) {
              return;
            }
          }
          await _downloadOne(manifest, code);
        }),
      );
    }
  }

  Future<bool> _downloadOne(UiMessageManifest manifest, String code) async {
    try {
      final bundle = await _api.bundle(code);
      await _cache.storeBundle(bundle);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _warnMissing(String details) {
    assert(() {
      debugPrint('[UiMessages] missing $details');
      return true;
    }());
  }
}

Locale localeForLanguage(String code) {
  final parts = code
      .replaceAll('_', '-')
      .split('-')
      .where((p) => p.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return const Locale('en');
  final language = parts[0].toLowerCase();
  if (parts.length == 1) return Locale(language);
  if (parts.length == 2 && parts[1].length == 4) {
    final script =
        parts[1][0].toUpperCase() + parts[1].substring(1).toLowerCase();
    return Locale.fromSubtags(languageCode: language, scriptCode: script);
  }
  if (parts.length == 2) {
    return Locale.fromSubtags(
      languageCode: language,
      countryCode: parts[1].toUpperCase(),
    );
  }
  return Locale(language);
}

/// Maps a client's advertised languages to the locales Flutter supports.
///
/// Every manifest language becomes a [Locale] so the framework's own Material
/// and Cupertino copy resolves for it. [active] is always included so the
/// current selection stays valid while a manifest is still loading; when
/// nothing is advertised the result falls back to `en` only.
List<Locale> supportedLocalesFor(UiMessageManifest? manifest, Locale active) {
  final locales = <Locale>[];

  void add(Locale locale) {
    final duplicate = locales.any(
      (item) =>
          item.languageCode == locale.languageCode &&
          item.scriptCode == locale.scriptCode &&
          item.countryCode == locale.countryCode,
    );
    if (!duplicate) locales.add(locale);
  }

  for (final language in manifest?.languages ?? const <UiMessageLanguage>[]) {
    final code = language.code.trim();
    if (code.isEmpty) continue;
    add(localeForLanguage(code));
  }
  if (locales.isEmpty) add(const Locale('en'));

  final activeCode = active.languageCode.trim();
  if (activeCode.isNotEmpty) add(Locale(activeCode));

  return List<Locale>.unmodifiable(locales);
}
