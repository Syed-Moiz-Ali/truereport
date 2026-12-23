import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// M5-07/REC-07: the client push seam.
///
/// The technician app has no push SDK yet - adding firebase_messaging (or an
/// APNs plugin) plus APNs/FCM credentials is a founder sign-off dependency -
/// so [NoopPushRegistrationProvider] is the default: it yields no token and
/// registers nothing. A future SDK-backed provider implements this interface
/// and the session lifecycle (sign-in registers, sign-out unregisters) keeps
/// working unchanged.
abstract class PushRegistrationProvider {
  /// This device's push token, or null when push is unavailable (no SDK, no
  /// permission, unsupported platform).
  Future<String?> obtainToken();

  /// Registers [token] for [platform] (`ANDROID` | `IOS` | `WEB`).
  Future<void> register(String token, String platform);

  /// Best-effort deactivation of a token this app registered.
  ///
  /// Called during sign-out, before the session is revoked: implementations
  /// must be bounded and must never throw (sign-out awaits them).
  Future<void> unregister(String token);
}

/// Default seam while no push SDK ships: no token, no calls, one debug log.
class NoopPushRegistrationProvider implements PushRegistrationProvider {
  NoopPushRegistrationProvider({void Function(String message)? log})
    : _log = log ?? debugPrint;

  final void Function(String message) _log;
  bool _logged = false;

  @override
  Future<String?> obtainToken() async {
    if (!_logged) {
      _logged = true;
      _log('[Push] no push SDK configured; token registration is skipped');
    }
    return null;
  }

  @override
  Future<void> register(String token, String platform) async {}

  @override
  Future<void> unregister(String token) async {}
}

/// Push seam for the session lifecycle.
///
/// The technician app overrides it with its device-token registration
/// provider; every other app keeps the no-op default.
final pushRegistrationProvider = Provider<PushRegistrationProvider>((ref) {
  // Holds the token -> server row id state across sign-in/sign-out, so it must
  // not be disposed when no screen listens (same reason as apiClientProvider).
  ref.keepAlive();
  return NoopPushRegistrationProvider();
});

/// Server platform code for this runtime (`ANDROID` | `IOS` | `WEB`), or null
/// when the target cannot receive push. Pure so the mapping is testable.
String? pushPlatformFor({
  required bool isWeb,
  required TargetPlatform platform,
}) {
  // Web first: a web build can report any TargetPlatform.
  if (isWeb) return 'WEB';
  return switch (platform) {
    TargetPlatform.android => 'ANDROID',
    TargetPlatform.iOS => 'IOS',
    _ => null,
  };
}

/// The runtime's push platform, resolved from the same device facts as the
/// rest of the app: web detection first, then the Flutter target platform.
final pushPlatformProvider = Provider<String?>((ref) {
  return pushPlatformFor(isWeb: kIsWeb, platform: defaultTargetPlatform);
});
