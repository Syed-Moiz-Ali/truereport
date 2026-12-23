import 'package:auth/auth.dart';
import 'package:technician_app/src/push/device_token_api.dart';

/// The push-SDK seam (REC-07 blocked part).
///
/// A real SDK (firebase_messaging / APNs) yields this device's token here once
/// the founder signs it off. Until then [NoopPushTokenSource] yields no token,
/// so nothing is registered and no delivery is ever pretended.
abstract class PushTokenSource {
  Future<String?> currentToken();
}

/// No push SDK ships yet: there is no token to register.
class NoopPushTokenSource implements PushTokenSource {
  const NoopPushTokenSource();

  @override
  Future<String?> currentToken() async => null;
}

/// Registers the SDK token with the server and deactivates it on sign-out.
///
/// Row ids are kept in memory for this app run: after a restart the next
/// sign-in re-registers the same token (server upsert) and stale rows are
/// deactivated server-side on device handover or an invalid-token answer.
class DeviceTokenPushRegistrationProvider implements PushRegistrationProvider {
  DeviceTokenPushRegistrationProvider(this._tokens, this._api);

  final PushTokenSource _tokens;
  final DeviceTokenApi _api;
  final Map<String, String> _rowIdsByToken = <String, String>{};

  @override
  Future<String?> obtainToken() => _tokens.currentToken();

  @override
  Future<void> register(String token, String platform) async {
    final row = await _api.register(token: token, platform: platform);
    _rowIdsByToken[token] = row.id;
  }

  @override
  Future<void> unregister(String token) async {
    final id = _rowIdsByToken.remove(token);
    if (id == null || id.isEmpty) return;
    await _api.unregister(id);
  }
}
