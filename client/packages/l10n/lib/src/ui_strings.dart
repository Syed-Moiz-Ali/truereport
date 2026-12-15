import 'package:flutter/widgets.dart';

import 'remote_english.dart';
import 'ui_messages/ui_message_key.dart';

/// Resolves a typed ARB-backed key (L2-01 bridge), or null when unknown.
typedef BundledStringResolver = String? Function(
  UiMessageKey key,
  Map<String, Object?>? args,
);

/// Resolves a flat (unqualified) key by name, merged-namespace order.
typedef BundledFlatResolver = String? Function(
  String flatKey,
  Map<String, Object?>? args,
);

/// Resolves a flat key only when its string takes no arguments.
typedef BundledNoArgsResolver = String? Function(String flatKey);

/// One thin accessor for every user-visible string.
///
/// Keys come from the backend catalogs; values are resolved from the active
/// bundle. There is no English fallback in Dart: an unknown key resolves to an
/// empty string, matching the generated-localizations contract.
///
/// Bundled mode ([UiStrings.fromBundled], L2-01) resolves the same API
/// synchronously from generated ARB localizations instead of the remote
/// map; the map mode above stays for the workshop/technician apps and for
/// tests that seed hand-written message maps.
@immutable
class UiStrings {
  const UiStrings._(
    this.messages, {
    this._resolve,
    this._resolveFlat,
    this._resolveNoArgs,
  });

  factory UiStrings.fromMessages(Map<String, String> messages) =>
      UiStrings._(Map<String, String>.unmodifiable(messages));

  /// Synchronous bundled-ARB resolution (platform app, L2-01).
  ///
  /// [resolve] maps a qualified key to its generated getter; [resolveFlat]
  /// implements the by-name merged lookup (client namespace wins, as the
  /// remote bundle did); [resolveNoArgs] returns the string only for
  /// parameterless keys. Unknown keys resolve exactly as in map mode:
  /// `''` from [call]/[raw], `null` from the flat resolvers.
  factory UiStrings.fromBundled({
    required BundledStringResolver resolve,
    required BundledFlatResolver resolveFlat,
    required BundledNoArgsResolver resolveNoArgs,
  }) => UiStrings._(
    const <String, String>{},
    resolve: resolve,
    resolveFlat: resolveFlat,
    resolveNoArgs: resolveNoArgs,
  );

  /// A bundle backed by the resolved backend messages.
  ///
  /// Used by tests and by the scope fallback; production always feeds the
  /// scope from the language selection.
  factory UiStrings.fromRemoteEnglish([Map<String, String>? overrides]) {
    if (overrides == null || overrides.isEmpty) {
      return UiStrings._(remoteEnglishValues);
    }
    return UiStrings.fromMessages(<String, String>{
      ...remoteEnglishValues,
      ...overrides,
    });
  }

  static const UiStrings empty = UiStrings._(<String, String>{});

  /// Convenience for `UiStrings.of(context)` call sites.
  static UiStrings of(BuildContext context) => UiStringsScope.of(context);

  final Map<String, String> messages;

  final BundledStringResolver? _resolve;
  final BundledFlatResolver? _resolveFlat;
  final BundledNoArgsResolver? _resolveNoArgs;

  String call(UiMessageKey key, [Map<String, Object?>? args]) {
    if (_resolve != null) {
      return _resolve(key, args) ?? _resolveFlat?.call(key.key, args) ?? '';
    }
    final template = messages[key.key];
    if (template == null || template.isEmpty) {
      return '';
    }
    if (args == null) {
      return template;
    }
    return formatRemoteMessage(template, args);
  }

  /// Resolves a flat backend key (reference `labelKey`, test fixture, ...).
  String raw(String backendKey, [Map<String, Object?>? args]) {
    if (_resolveFlat != null) {
      return _resolveFlat(backendKey, args) ?? '';
    }
    final template = messages[backendKey];
    if (template == null || template.isEmpty) {
      return '';
    }
    if (args == null) {
      return template;
    }
    return formatRemoteMessage(template, args);
  }

  /// Resolves a flat backend key, returning `null` when absent or empty.
  ///
  /// Bundled mode only resolves parameterless keys here: a generated getter
  /// cannot be called without its arguments, so a parameterized key returns
  /// `null` and callers use their existing fallbacks (the platform app's
  /// label-key callers only resolve parameterless keys).
  String? resolveFlatKey(String key) {
    if (key.isEmpty) return null;
    if (_resolveNoArgs != null) {
      final value = _resolveNoArgs(key);
      return value != null && value.isNotEmpty ? value : null;
    }
    final value = messages[key];
    return value != null && value.isNotEmpty ? value : null;
  }

  /// Resolves a runtime-qualified key such as `platform_admin.some.key`.
  ///
  /// Strips a known namespace prefix (`common`, `platform_admin`,
  /// `workshop_admin`, `technician`) and looks up the key in [messages].
  /// Returns `null` when malformed or absent.
  String? resolveQualifiedKey(String qualified) {
    final dot = qualified.indexOf('.');
    if (dot <= 0 || dot == qualified.length - 1) return null;
    final namespace = qualified.substring(0, dot);
    const known = <String>{
      'common',
      'platform_admin',
      'workshop_admin',
      'technician',
    };
    if (!known.contains(namespace)) return null;
    return resolveFlatKey(qualified.substring(dot + 1));
  }
}

/// Provides [UiStrings] to the widget tree without Riverpod.
class UiStringsScope extends InheritedWidget {
  const UiStringsScope({
    required this.strings,
    required super.child,
    super.key,
  });

  final UiStrings strings;

  static UiStrings of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<UiStringsScope>();
    if (scope != null) {
      return scope.strings;
    }
    // Widget tests that pump a screen directly have no app shell. The backend
    // English bundle is already installed by their test config, so serve that
    // instead of failing the whole tree.
    return UiStrings.fromRemoteEnglish();
  }

  @override
  bool updateShouldNotify(UiStringsScope oldWidget) =>
      !identical(strings, oldWidget.strings) ||
      strings.messages != oldWidget.strings.messages;
}
