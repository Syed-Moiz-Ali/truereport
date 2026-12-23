import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/push/device_token_api.dart';
import 'package:technician_app/src/push/push_registration.dart';

/// REC-07: the API-backed registration provider.
///
/// No push SDK exists, so the shipped token source is the no-op and nothing is
/// ever sent; these tests pin that, and pin the token -> row id bookkeeping a
/// future SDK-backed source will exercise.
class _RecordingDeviceTokenApi implements DeviceTokenApi {
  final List<String> calls = <String>[];
  String rowId = 'row-1';

  @override
  Future<DeviceTokenRow> register({
    required String token,
    required String platform,
  }) async {
    calls.add('register:$token:$platform');
    return DeviceTokenRow(id: rowId, platform: platform);
  }

  @override
  Future<void> unregister(String id) async {
    calls.add('unregister:$id');
  }
}

class _FixedTokenSource implements PushTokenSource {
  _FixedTokenSource(this.token);

  final String? token;

  @override
  Future<String?> currentToken() async => token;
}

void main() {
  test('no SDK: no token and no API call', () async {
    final api = _RecordingDeviceTokenApi();
    final provider = DeviceTokenPushRegistrationProvider(
      const NoopPushTokenSource(),
      api,
    );

    expect(await provider.obtainToken(), isNull);
    expect(api.calls, isEmpty);
  });

  test('a token registers once and unregisters the same row', () async {
    final api = _RecordingDeviceTokenApi();
    final provider = DeviceTokenPushRegistrationProvider(
      _FixedTokenSource('tok-123456'),
      api,
    );

    final token = await provider.obtainToken();
    await provider.register(token!, 'ANDROID');
    await provider.unregister(token);

    expect(api.calls, <String>[
      'register:tok-123456:ANDROID',
      'unregister:row-1',
    ]);
  });

  test('unregister without a registration is a no-op', () async {
    final api = _RecordingDeviceTokenApi();
    final provider = DeviceTokenPushRegistrationProvider(
      _FixedTokenSource('tok-123456'),
      api,
    );

    await provider.unregister('tok-123456');

    expect(api.calls, isEmpty);
  });
}
